<div align="center">

# Textile Automation Platform — AWS Cloud Deployment & CI/CD

**A multi-service e-commerce and AI application deployed on AWS with Terraform, Docker, Amazon ECS on Fargate, Amazon RDS for PostgreSQL and keyless GitHub Actions pipelines.**

![AWS](https://img.shields.io/badge/AWS-ap--southeast--1-FF9900?style=flat-square&logo=amazonwebservices&logoColor=white)
![Terraform](https://img.shields.io/badge/IaC-Terraform-7B42BC?style=flat-square&logo=terraform&logoColor=white)
![Docker](https://img.shields.io/badge/Containers-Docker-2496ED?style=flat-square&logo=docker&logoColor=white)
![Amazon ECS](https://img.shields.io/badge/Compute-ECS%20Fargate-FF9900?style=flat-square)
![PostgreSQL](https://img.shields.io/badge/Database-RDS%20PostgreSQL-4169E1?style=flat-square&logo=postgresql&logoColor=white)
![GitHub Actions](https://img.shields.io/badge/CI%2FCD-GitHub%20Actions%20%2B%20OIDC-2088FF?style=flat-square&logo=githubactions&logoColor=white)
![Environment](https://img.shields.io/badge/Environment-Learning%20Lab-555555?style=flat-square)

[Architecture](docs/architecture/architecture-overview.md) ·
[Decisions](docs/architecture/decisions/README.md) ·
[CI/CD](docs/deployment/cicd-pipeline.md) ·
[Security](docs/security/security-overview.md) ·
[Runbook](docs/operations/runbook.md) ·
[Well-Architected review](docs/well-architected-review.md)

</div>

<br>

<p align="center">
  <a href="docs/architecture/aws-cloud-architecture.png">
    <img src="docs/architecture/aws-cloud-architecture.png" alt="Textile Automation Platform — AWS Cloud Architecture and CI/CD Automation" width="100%">
  </a>
</p>

> **Scope:** this repository is an independent AWS deployment of the [textile-automation-platform](https://github.com/DininduAkalanka/textile-automation-platform) application, built as a cloud engineering and DevOps lab. It is fully separate from the commercial production system (Vercel, Render, Cloudflare), which it never modifies. It is a working cloud architecture, **not a production-certified environment**. See the [Well-Architected review](docs/well-architected-review.md) for the gap analysis.

---

## Contents

- [Overview](#overview)
- [Architecture](#architecture)
- [Technology stack](#technology-stack)
- [Infrastructure as Code](#infrastructure-as-code)
- [CI/CD pipeline](#cicd-pipeline)
- [Security](#security)
- [Operations](#operations)
- [Verification](#verification)
- [Deployment evidence](#deployment-evidence)
- [Production readiness](#production-readiness)
- [Repository structure](#repository-structure)
- [Getting started](#getting-started)
- [Documentation](#documentation)

---

## Overview

The platform has three services: a **Next.js** storefront and admin UI, a **NestJS** REST API, and a **FastAPI** AI service that answers product questions with retrieval-augmented generation (RAG). This project runs the whole stack on AWS and automates three independent processes:

| Process | Flow | Outcome |
| --- | --- | --- |
| Infrastructure provisioning | Terraform → AWS APIs | Network, load balancer, containers, database, discovery and logging defined as code |
| Application release | `git push` → GitHub Actions → ECR → ECS revision → verification | Each service ships independently, with immutable image versions |
| Application traffic | Browser → ALB → Next.js / NestJS → RDS · FastAPI → Groq LLM | Storefront, API and AI features served from AWS |

**Key outcomes**

- **Infrastructure as Code:** a two-AZ VPC with six subnets across public, application and database tiers, plus the ALB, ECS, RDS, ECR, Cloud Map and CloudWatch, all managed by Terraform with an S3 remote state backend.
- **Serverless containers:** three services on Amazon ECS with AWS Fargate, with no servers to patch.
- **Keyless CI/CD:** GitHub Actions authenticates through OIDC and AWS STS. No AWS access keys are stored in GitHub.
- **Independent releases:** three path-filtered workflows build, push, register, deploy and verify each service on its own.
- **Service discovery:** AWS Cloud Map private DNS (`textile-lab.internal`) removes any dependency on task IP addresses.
- **Managed data:** RDS for PostgreSQL in private database subnets, with credentials in AWS Secrets Manager.

---

## Architecture

| Zone (diagram above) | Components | Responsibility |
| --- | --- | --- |
| Source control and CI/CD | GitHub repository, three GitHub Actions workflows, Docker build, GitHub OIDC | Build versioned images and start deployments without stored AWS keys |
| Identity and deployment management | AWS STS, IAM deployment role, ECS revision and service update | Temporary credentials, task-definition registration, service rollout |
| Amazon ECR | `textile-lab/frontend`, `textile-lab/backend`, `textile-lab/ai` | Private registries with immutable tags |
| Public subnets (AZ A + AZ B) | Internet Gateway, internet-facing ALB, frontend and backend target groups | Public entry point and path-based routing |
| Amazon ECS on Fargate | Next.js `:3000`, NestJS `:3001`, FastAPI `:8000` (one task each) | Application runtime |
| Private DB subnets (AZ A + AZ B) | RDS for PostgreSQL `:5432`, migration task | Persistent data and on-demand schema migration |
| AWS Cloud Map | `backend.textile-lab.internal`, `ai.textile-lab.internal` | Internal service discovery |
| Security and observability | Execution roles, Secrets Manager, CloudWatch, security groups | Startup permissions, protected configuration, logs and metrics, traffic restriction |

<details>
<summary><b>Network topology</b></summary>
<br>

![Network topology](docs/architecture/diagrams/network-topology.png)

| Tier | Subnets | Default route | Used by |
| --- | --- | --- | --- |
| Public | `textile-lab-public-a`, `textile-lab-public-b` | Internet Gateway | ALB, ECS tasks (public IP, restricted security groups) |
| Application | `textile-lab-app-a`, `textile-lab-app-b` | Local only | Reserved for a private-task design |
| Database | `textile-lab-db-a`, `textile-lab-db-b` | Local only | RDS DB subnet group |

The lab deliberately runs without a NAT Gateway to keep fixed costs low ([ADR-0002](docs/architecture/decisions/0002-public-subnet-tasks-without-nat-gateway.md)).

</details>

Full detail: [Architecture overview](docs/architecture/architecture-overview.md) · [Architecture Decision Records](docs/architecture/decisions/README.md)

---

## Technology stack

| Layer | Technology |
| --- | --- |
| Application | Next.js, NestJS with Prisma ORM, FastAPI (Python), Groq LLM API |
| Compute | Amazon ECS on AWS Fargate |
| Data | Amazon RDS for PostgreSQL (`db.t4g.micro`) |
| Networking | Amazon VPC, Application Load Balancer, Internet Gateway, security groups |
| Service discovery | AWS Cloud Map (private DNS) |
| Containers | Docker, Amazon ECR (immutable tags) |
| Identity and secrets | AWS IAM, AWS STS, GitHub OIDC, AWS Secrets Manager |
| Observability | Amazon CloudWatch Logs and metrics |
| Infrastructure as Code | Terraform with S3 remote state |
| CI/CD | GitHub Actions |

---

## Infrastructure as Code

Terraform manages the network, load balancing, containers, database, service discovery and logging. GitHub Actions owns the **active application revision**, so infrastructure changes never roll back a release ([ADR-0004](docs/architecture/decisions/0004-separate-infrastructure-and-release-ownership.md)).

<details>
<summary><b>Terraform dependency graph</b></summary>
<br>

![Terraform dependency graph](docs/architecture/terraform-dependencies.png)

</details>

Full detail: [Infrastructure as Code (Terraform)](docs/infrastructure/terraform.md)

---

## CI/CD pipeline

![Release pipeline](docs/architecture/diagrams/cicd-release-pipeline.png)

| Workflow | Trigger | Target |
| --- | --- | --- |
| `deploy-frontend.yml` | Push to `main` changing `frontend/`, or manual | `textile-lab-frontend` |
| `deploy-backend.yml` | Push to `main` changing `backend/`, or manual | `textile-lab-backend` |
| `deploy-ai.yml` | Push to `main` changing `ai/`, or manual | `textile-lab-ai` |

Every release builds an image, tags it `ci-<commit-sha>-<run-id>-<run-attempt>`, authenticates through OIDC, pushes it to ECR, registers a new task-definition revision, updates the ECS service, and confirms that the expected revision reaches a steady state.

| Recorded run | Result | Duration |
| --- | --- | --- |
| Frontend, push to `main` | Success | 4 m 19 s |
| Backend, improved stability verification | Success | 11 m 34 s |
| AI, push to `main` | Success | 5 m 8 s |

Full detail: [CI/CD pipeline](docs/deployment/cicd-pipeline.md)

---

## Security

| Control | Implementation |
| --- | --- |
| Keyless deployments | GitHub OIDC → AWS STS short-lived credentials. Trust scoped to repository and branch. |
| Separation of duties | Deployment role separate from the ECS task execution roles |
| Secrets | AWS Secrets Manager, injected at task start. Nothing secret is stored in Git. |
| Network segmentation | Public, application and database tiers. RDS reachable only on TCP 5432 from approved workloads. |
| Edge exposure | ALB is the single public entry point. Backend reachable only on permitted API paths. |
| Service-to-service | Internal API key between the backend and AI services |
| Supply chain | Immutable, traceable image tags |

> **Security notice:** the lab endpoint uses plain HTTP. Do not enter real passwords, payment details or personal data.

Full detail: [Security overview](docs/security/security-overview.md) · [Security policy](SECURITY.md)

---

## Operations

| Need | Where |
| --- | --- |
| Check health, deploy, roll back, run migrations, scale, pause | [Runbook](docs/operations/runbook.md) |
| Investigate failures | [Troubleshooting playbooks](docs/operations/troubleshooting.md) |
| Decommission or rebuild | [Teardown and recovery](docs/operations/teardown-and-recovery.md) |
| Understand and control spend | [Cost management](docs/cost/cost-management.md) |

```powershell
# Environment health at a glance
aws ecs describe-services --cluster textile-lab-cluster `
  --services textile-lab-frontend textile-lab-backend textile-lab-ai `
  --query "services[].{Service:serviceName,Desired:desiredCount,Running:runningCount,Pending:pendingCount}" `
  --output table --profile textile-lab --region ap-southeast-1
```

---

## Verification

Observed on **30 November 2026**, from the AWS console, ECS service events, CloudWatch logs and GitHub Actions runs.

| Check | Status |
| --- | --- |
| Three ECS services active at steady state (1/1 tasks, rollout completed) | Verified |
| Frontend and backend ALB targets healthy | Verified |
| RDS for PostgreSQL available, application connected | Verified |
| Cloud Map discovery for `backend` and `ai` | Verified |
| Backend → AI API-key authentication (valid accepted, invalid rejected) | Verified |
| Storefront and product pages served through the ALB | Verified |
| Automated deployments for all three services | Verified |
| End-to-end authenticated customer journey | Not yet verified |
| Load and performance testing | Planned |
| Backup restore and disaster recovery drill | Planned |

---

## Deployment evidence

Captured from the live AWS environment on 30 November 2026. Account identifiers, ARNs, endpoints and IP addresses are redacted.

| ECS services running: 3/3 active, deployments completed | Healthy load balancer target |
| :---: | :---: |
| <a href="docs/evidence/02-ecs-services-running.png"><img src="docs/evidence/02-ecs-services-running.png" alt="ECS services running" width="100%"></a> | <a href="docs/evidence/07-alb-frontend-target-group.png"><img src="docs/evidence/07-alb-frontend-target-group.png" alt="Healthy ALB frontend target group" width="100%"></a> |
| **VPC: 6 subnets across 2 AZs, 3 route tiers** | **Backend target health and resource utilization** |
| <a href="docs/evidence/08-vpc-resource-map.png"><img src="docs/evidence/08-vpc-resource-map.png" alt="VPC resource map" width="100%"></a> | <a href="docs/evidence/03-ecs-backend-health-metrics.png"><img src="docs/evidence/03-ecs-backend-health-metrics.png" alt="Backend health and metrics" width="100%"></a> |
| **RDS PostgreSQL with Secrets Manager-managed credentials** | **GitHub OIDC identity provider for keyless CI/CD** |
| <a href="docs/evidence/12-rds-connectivity-security.png"><img src="docs/evidence/12-rds-connectivity-security.png" alt="RDS connectivity and security" width="100%"></a> | <a href="docs/evidence/10-iam-github-oidc-provider.png"><img src="docs/evidence/10-iam-github-oidc-provider.png" alt="IAM GitHub OIDC provider" width="100%"></a> |

<details>
<summary><b>More evidence: ECS cluster, ALB, Cloud Map, RDS, backend target group</b></summary>
<br>

| ECS cluster overview | Application Load Balancer and listener |
| :---: | :---: |
| <img src="docs/evidence/01-ecs-cluster-overview.png" alt="ECS cluster overview" width="100%"> | <img src="docs/evidence/05-alb-details-and-listener.png" alt="ALB details and listener" width="100%"> |
| **Backend target group** | **Cloud Map namespace and services** |
| <img src="docs/evidence/06-alb-backend-target-group.png" alt="Backend target group" width="100%"> | <img src="docs/evidence/09-cloud-map-namespace-services.png" alt="Cloud Map namespace" width="100%"> |
| **RDS database list** | **RDS dashboard** |
| <img src="docs/evidence/04-rds-database-available.png" alt="RDS database available" width="100%"> | <img src="docs/evidence/11-rds-dashboard.png" alt="RDS dashboard" width="100%"> |

</details>

What each screenshot shows, and what was redacted: [`docs/evidence/REDACTION-NOTES.md`](docs/evidence/REDACTION-NOTES.md)

---

## Production readiness

The lab trades some production guarantees for low cost. The right-hand column lists what production would need. Those items are **not** implemented.

| Area | This lab | Production target |
| --- | --- | --- |
| Transport | HTTP-only ALB | HTTPS (ACM), HTTP→HTTPS redirect, custom domain |
| Task networking | Public subnets with public IPs | Private subnets with NAT Gateway or VPC endpoints |
| Availability | One task per service, Single-AZ RDS | Multiple tasks across AZs, Multi-AZ RDS, tested restore |
| Release safety | Revision-aware verification, manual rollback | Tests, security scans, ECS circuit breaker with automatic rollback |
| Observability | Logs, ECS and ALB metrics | Alarms, dashboards, tracing, SLOs |
| Edge protection | Security groups, path rules | AWS WAF, CloudFront |

Full assessment against all six pillars: [Well-Architected review](docs/well-architected-review.md)

---

## Repository structure

```text
textile-automation-aws-deployment/
├── .github/workflows/
│   ├── deploy-frontend.yml
│   ├── deploy-backend.yml
│   └── deploy-ai.yml
├── frontend/                      Next.js storefront and admin UI
├── backend/                       NestJS API, Prisma schema and migrations
├── ai/                            FastAPI RAG service
├── terraform/                     AWS infrastructure
├── docs/
│   ├── README.md                  Documentation index
│   ├── architecture/
│   │   ├── architecture-overview.md
│   │   ├── aws-cloud-architecture.png
│   │   ├── terraform-dependencies.png
│   │   ├── diagrams/              Network, pipeline and OIDC diagrams (SVG + PNG)
│   │   └── decisions/             Architecture Decision Records
│   ├── infrastructure/terraform.md
│   ├── deployment/cicd-pipeline.md
│   ├── security/security-overview.md
│   ├── operations/                Runbook, troubleshooting, teardown and recovery
│   ├── cost/cost-management.md
│   ├── evidence/                  Redacted AWS console screenshots
│   ├── well-architected-review.md
│   └── textile-aws-devops-learning-roadmap.md
├── SECURITY.md
└── README.md
```

---

## Getting started

> **Cost notice:** these steps create billable AWS resources. Confirm the account, region and profile first, and never point this configuration at a production account.

**Prerequisites:** an AWS account with an MFA-protected IAM operator identity, the AWS CLI v2, Terraform, Docker and Git.

1. **Bootstrap (one-time):** S3 state bucket, GitHub OIDC identity provider, deployment role trusted only by this repository and branch, ECS task execution roles, and Secrets Manager entries.
2. **Provision:**
   ```bash
   cd terraform
   terraform init && terraform validate
   terraform plan -out=lab.tfplan        # PowerShell: terraform plan "-out=lab.tfplan"
   terraform apply lab.tfplan
   ```
3. **Initialize the database:** run the standalone migration task. See [RB-06](docs/operations/runbook.md#rb-06-run-database-migrations).
4. **Deploy:** push to a service path on `main`, or run a workflow manually from the **Actions** tab.
5. **Verify:** see [RB-01](docs/operations/runbook.md#rb-01-check-environment-health).

---

## Documentation

| Document | Description |
| --- | --- |
| [Documentation index](docs/README.md) | Map of all technical documentation and diagrams |
| [Architecture overview](docs/architecture/architecture-overview.md) | Components, network, flows, quality attributes |
| [Architecture Decision Records](docs/architecture/decisions/README.md) | Why the system is built this way |
| [Infrastructure as Code](docs/infrastructure/terraform.md) | Terraform inventory, conventions and workflow |
| [CI/CD pipeline](docs/deployment/cicd-pipeline.md) | Release stages, OIDC, permissions, rollback |
| [Security overview](docs/security/security-overview.md) | Controls, gaps and hardening backlog |
| [Runbook](docs/operations/runbook.md) · [Troubleshooting](docs/operations/troubleshooting.md) | Operating and investigating the environment |
| [Teardown and recovery](docs/operations/teardown-and-recovery.md) | Decommissioning and rebuild |
| [Cost management](docs/cost/cost-management.md) | Cost drivers and guardrails |
| [Well-Architected review](docs/well-architected-review.md) | Six-pillar assessment and improvement plan |
| [Deployment evidence](docs/evidence/REDACTION-NOTES.md) | Redacted AWS console screenshots and what each one shows |
| [Implementation record](docs/textile-aws-devops-learning-roadmap.md) | Full phase-by-phase learning and build journal |

---

<div align="center">

**Dinindu Akalanka** · [GitHub](https://github.com/DininduAkalanka)

<sub>AWS DevOps Learning Lab · Terraform · Docker · Amazon ECS · GitHub Actions</sub>

</div>