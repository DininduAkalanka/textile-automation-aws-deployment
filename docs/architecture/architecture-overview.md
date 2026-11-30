# Architecture Overview

| | |
| --- | --- |
| **System** | Textile Automation Platform: AWS deployment (`textile-lab`) |
| **Environment** | Learning lab, AWS Asia Pacific (Singapore) `ap-southeast-1` |
| **Document owner** | Dinindu Akalanka |
| **Last reviewed** | 2026-11-30 |
| **Status** | As built |

---

## 1. Purpose and scope

This document describes the **as-built** AWS architecture of the `textile-lab` environment: the components, how they connect, how traffic and releases flow, and the main design constraints. Decisions and their trade-offs are recorded separately as [Architecture Decision Records](decisions/README.md).

**In scope:** AWS infrastructure in `ap-southeast-1`, the three containerized services, the release pipeline, and the supporting identity, secrets, discovery and logging services.

**Out of scope:** the commercial production deployment (Vercel, Render, Cloudflare and its production database). The lab never touches it.

## 2. System context

![AWS cloud architecture](aws-cloud-architecture.png)

| Actor / system | Interaction |
| --- | --- |
| Customers and administrators | Use the storefront and admin UI over HTTP through the Application Load Balancer |
| Developer | Pushes changes to the GitHub repository, which triggers service-specific release workflows |
| GitHub Actions | Builds images and deploys to AWS using short-lived credentials obtained through OIDC |
| Groq LLM API | External inference provider called by the AI service over HTTPS |
| Terraform operator | Provisions and changes AWS infrastructure from a workstation using the S3 remote state |

## 3. Component catalogue

### 3.1 Application services

| Service | Runtime | Port | ECS service | Desired count | Discovery name | Exposure |
| --- | --- | ---: | --- | ---: | --- | --- |
| Frontend | Next.js | 3000 | `textile-lab-frontend` | 1 | — | Public, ALB default action |
| Backend | NestJS + Prisma | 3001 | `textile-lab-backend` | 1 | `backend.textile-lab.internal` | Public for permitted API paths only, plus internal |
| AI | FastAPI (Python) | 8000 | `textile-lab-ai` | 1 | `ai.textile-lab.internal` | Internal only |
| Migration | Prisma (one-off) | — | Standalone task definition | On demand | — | None |
| Smoke test | Connectivity check (one-off) | — | Standalone task definition | On demand | — | None |

### 3.2 Platform services

| Capability | AWS service | Resource |
| --- | --- | --- |
| Container registry | Amazon ECR | `textile-lab/frontend`, `textile-lab/backend`, `textile-lab/ai` (private, immutable tags) |
| Container orchestration | Amazon ECS on AWS Fargate | `textile-lab-cluster` |
| Load balancing | Application Load Balancer | `textile-lab-alb`, target groups `textile-lab-frontend-tg` and `textile-lab-backend-tg` (IP targets) |
| Relational database | Amazon RDS for PostgreSQL | `textile-lab-postgres` (`db.t4g.micro`, Single-AZ), database `textile_lab_db` |
| Service discovery | AWS Cloud Map | Private DNS namespace `textile-lab.internal` |
| Secrets | AWS Secrets Manager | Application secrets and the RDS-managed master credential |
| Logging and metrics | Amazon CloudWatch | `/ecs/textile-lab-frontend`, `/ecs/textile-lab-backend`, `/ecs/textile-lab-ai` |
| Deployment identity | IAM + AWS STS + GitHub OIDC provider | `textile-lab-github-actions-role` |
| Infrastructure as Code | Terraform | S3 remote state backend |

## 4. Network architecture

![Network topology](diagrams/network-topology.png)

The VPC `10.20.0.0/16` spans two Availability Zones (`ap-southeast-1a`, `ap-southeast-1b`), with three subnet tiers in each.

| Tier | Subnets | Route table | Default route | Workloads |
| --- | --- | --- | --- | --- |
| Public | `textile-lab-public-a`, `textile-lab-public-b` | `textile-lab-public-rt` | `0.0.0.0/0 → textile-lab-igw` | ALB, ECS Fargate tasks |
| Application | `textile-lab-app-a`, `textile-lab-app-b` | `textile-lab-app-rt` | Local only | None (reserved for a private-task design) |
| Database | `textile-lab-db-a`, `textile-lab-db-b` | `textile-lab-db-rt` | Local only | RDS DB subnet group |

**Key characteristics**

- ECS tasks receive public IP addresses so they can reach ECR, Secrets Manager, CloudWatch and the Groq API through the Internet Gateway **without a NAT Gateway** ([ADR-0002](decisions/0002-public-subnet-tasks-without-nat-gateway.md)). Inbound access to tasks is restricted by security group rules, and the ALB is the intended public entry point. Review the rule set before any change in exposure.
- RDS lives in the database subnet group with no route to the internet. Port 5432 is reachable only from the application, migration and smoke-test workloads.
- Security group rules are defined as individual Terraform resources (`aws_vpc_security_group_ingress_rule` / `aws_vpc_security_group_egress_rule`), so each permitted flow can be reviewed on its own.

### 4.1 Traffic matrix

| # | Source | Destination | Protocol / port | Purpose |
| ---: | --- | --- | --- | --- |
| 1 | Internet | ALB | HTTP 80 | Public lab access |
| 2 | ALB | Frontend tasks | HTTP 3000 | Default listener action |
| 3 | ALB | Backend tasks | HTTP 3001 | Permitted API paths (`backend_public` rule) |
| 4 | Frontend | Backend | HTTP 3001 | Server-side API calls via `backend.textile-lab.internal` |
| 5 | Backend | AI | HTTP 8000 | Internal requests with an API key, via `ai.textile-lab.internal` |
| 6 | Backend, AI, migration | RDS | TCP 5432 | Persistence, product retrieval, schema migration |
| 7 | AI | Groq API | HTTPS 443 | LLM inference |
| 8 | ECS tasks | ECR, Secrets Manager, CloudWatch | HTTPS 443 | Image pulls, startup secrets, logs |

## 5. Runtime flows

### 5.1 Storefront request

1. The browser sends an HTTP request to the ALB on port 80.
2. The HTTP listener checks its rules in priority order. Permitted API paths go to `textile-lab-backend-tg` (`backend_public` rule), a `backend_restricted` rule keeps sensitive backend routes off the public listener, and everything else goes to `textile-lab-frontend-tg`.
3. The frontend renders the page and calls the backend over private DNS for server-side data.
4. The backend reads from and writes to RDS PostgreSQL and returns the response.

### 5.2 AI product assistance (RAG)

1. The frontend sends a request to the backend.
2. The backend calls the AI service at `ai.textile-lab.internal:8000`, authenticating with an internal API key. Requests with a missing or invalid key are rejected.
3. The AI service retrieves the relevant product data from RDS.
4. When inference is configured, the AI service sends the retrieved context to the Groq API over HTTPS.
5. The result returns through the backend to the user.

RAG grounds responses in retrieved data but does not guarantee that every generated answer is correct.

### 5.3 Application release

See [CI/CD pipeline](../deployment/cicd-pipeline.md). Summary: a push to `main` that changes a service's path triggers that service's workflow. The workflow builds the image, authenticates through OIDC, pushes an immutably tagged image to ECR, registers a new task-definition revision, updates the ECS service and verifies that the expected revision reaches a steady state.

### 5.4 Database schema change

Schema migrations are applied by a standalone ECS Fargate task that runs Prisma migrations against RDS, using credentials from Secrets Manager. The task is run manually and exits when it finishes. Demo seeding is a separate, explicitly enabled step ([ADR-0007](decisions/0007-manual-database-migration-task.md)).

## 6. Quality attributes

| Attribute | As-built position | Notes |
| --- | --- | --- |
| Availability | One task per service. The ALB and subnets span 2 AZs. RDS is Single-AZ. | Losing a task or an AZ causes a brief outage until ECS replaces the task. Not designed for high availability. |
| Scalability | Fixed desired count | Fargate and the ALB support horizontal scaling. Service auto scaling is not configured. |
| Security | OIDC deployments, Secrets Manager, scoped security groups, path-restricted ALB rules | Public endpoint is HTTP only. See [Security overview](../security/security-overview.md). |
| Operability | CloudWatch logs, ECS events, target health, Terraform-managed resources | No alarms or dashboards yet. See [Runbook](../operations/runbook.md). |
| Cost | No NAT Gateway, small Fargate tasks, burstable `db.t4g.micro` | See [Cost management](../cost/cost-management.md). |
| Deployability | Independent per-service pipelines, immutable images | No automated tests or rollback yet. |

Over a 3-hour observation window, the backend averaged under 1% CPU (peak about 2.6%) and about 5.8% memory. That leaves room to cut task sizes, or plenty of headroom for load testing.

## 7. Constraints and assumptions

- **Cost-constrained lab:** the design favors low fixed cost over redundancy (single tasks, no NAT Gateway, Single-AZ RDS).
- **Separation from production:** separate repository, AWS environment and database. No shared DNS or credentials.
- **HTTP only:** no ACM certificate or custom domain is configured. Don't use the lab with real credentials or customer data.
- **Bootstrap resources outside Terraform:** the GitHub OIDC provider, IAM roles and Secrets Manager secrets are referenced, not created, by the captured Terraform configuration.

## 8. Related documents

- [Architecture Decision Records](decisions/README.md)
- [Infrastructure as Code (Terraform)](../infrastructure/terraform.md)
- [CI/CD pipeline](../deployment/cicd-pipeline.md)
- [Security overview](../security/security-overview.md)
- [Well-Architected review](../well-architected-review.md)
