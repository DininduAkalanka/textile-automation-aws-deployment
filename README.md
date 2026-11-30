<div align="center">

# Textile Automation Platform — AWS Cloud Deployment & CI/CD

**A multi-service e-commerce and AI application deployed to AWS with Terraform, Docker, ECS Fargate, RDS PostgreSQL and keyless GitHub Actions pipelines.**

![AWS](https://img.shields.io/badge/AWS-ap--southeast--1-FF9900?logo=amazonwebservices&logoColor=white&style=flat-square)
![Terraform](https://img.shields.io/badge/IaC-Terraform-7B42BC?logo=terraform&logoColor=white&style=flat-square)
![Docker](https://img.shields.io/badge/Containers-Docker-2496ED?logo=docker&logoColor=white&style=flat-square)
![ECS Fargate](https://img.shields.io/badge/Compute-ECS%20Fargate-FF9900?logo=amazonecs&logoColor=white&style=flat-square)
![PostgreSQL](https://img.shields.io/badge/Database-RDS%20PostgreSQL-4169E1?logo=postgresql&logoColor=white&style=flat-square)
![GitHub Actions](https://img.shields.io/badge/CI%2FCD-GitHub%20Actions%20%2B%20OIDC-2088FF?logo=githubactions&logoColor=white&style=flat-square)
![Status](https://img.shields.io/badge/Environment-Learning%20Lab-lightgrey?style=flat-square)

</div>

<br>

<p align="center">
  <a href="docs/architecture/aws-cloud-architecture.png">
   <img width="2440" height="1231" alt="Untitled Map - Textile Automation Platform — AWS Cloud Architecture   CICD" src="https://github.com/user-attachments/assets/fd987b24-0dc2-413a-ac48-fba712dfa3bd" />

  </a>
</p>
<p align="center"><sub>AWS Cloud Architecture & CI/CD Automation — click to open full resolution</sub></p>

> **Note:** This repository is an **independent AWS deployment of the [textile-automation-platform](https://github.com/DininduAkalanka/textile-automation-platform) application**, built as a cloud engineering and DevOps lab. It is fully separate from the commercial production site (Vercel + Render + Cloudflare), which this project never touches. It is a working cloud architecture, **not a production-certified environment**. See [Production readiness](#production-readiness).

---

## Table of contents

- [Overview](#overview)
- [Architecture](#architecture)
- [Technology stack](#technology-stack)
- [Infrastructure as Code](#infrastructure-as-code)
- [CI/CD pipelines](#cicd-pipelines)
- [Security design](#security-design)
- [Observability and operations](#observability-and-operations)
- [Deployment evidence](#deployment-evidence)
- [Engineering challenges solved](#engineering-challenges-solved)
- [Production readiness](#production-readiness)
- [Repository structure](#repository-structure)
- [Getting started](#getting-started)
- [Cost and lifecycle](#cost-and-lifecycle)
- [Roadmap](#roadmap)
- [Documentation](#documentation)

---

## Overview

The Textile Automation Platform has three services: a **Next.js** storefront and admin UI, a **NestJS** REST API, and a **FastAPI** AI service that answers product questions using retrieval-augmented generation (RAG). This project moves the whole stack onto AWS in three layers, each automated separately:

| Layer | Flow | Outcome |
| --- | --- | --- |
| **Infrastructure provisioning** | Terraform → AWS APIs | VPC, load balancer, ECS cluster, RDS, ECR, service discovery and logging exist as code |
| **Application release** | `git push` → GitHub Actions → Docker → ECR → ECS revision → stability check | Each service ships on its own, with immutable image versions |
| **Application traffic** | Browser → ALB → Next.js / NestJS → RDS, FastAPI → Groq LLM | Customers browse the store, and the backend serves the API and AI features |

### Highlights

- **Infrastructure as Code:** a 2-AZ VPC with 6 subnets (public, app and database tiers), an ALB, ECS, RDS, ECR, Cloud Map and CloudWatch, all managed by Terraform with an S3 remote state backend.
- **Three containerized services** running on **ECS Fargate**, with no EC2 servers to patch.
- **No stored AWS keys:** GitHub Actions gets short-lived credentials through **OIDC + STS**. No long-lived AWS access keys are stored in GitHub.
- **Three independent CI/CD pipelines** (frontend, backend, AI). Each builds, tags and pushes its image, registers an ECS task-definition revision and checks that the rollout is stable.
- **Service discovery** with an AWS Cloud Map private DNS namespace (`textile-lab.internal`), so services never depend on task IP addresses.
- **Managed PostgreSQL** on RDS in private database subnets, with the master credentials managed in Secrets Manager.
- **Health-checked routing:** ALB target groups with IP targets and path-based rules that send only permitted API routes to the backend.

---

## Architecture

The [architecture diagram](docs/architecture/aws-cloud-architecture.png) at the top of this page is organized into the following zones.

| Diagram zone | Components | Role |
| --- | --- | --- |
| **Source Control & CI/CD Automation** | Developer, GitHub repository, three GitHub Actions workflows, Docker build, GitHub OIDC | Builds versioned images and starts deployments without stored AWS keys |
| **AWS Identity & Deployment Management** | AWS STS, IAM deployment role, ECS task revision and service update | Exchanges the OIDC token for temporary credentials, then registers revisions and updates services |
| **Amazon ECR** | `textile-lab/frontend`, `textile-lab/backend`, `textile-lab/ai` | Private, immutable-tag image repositories |
| **Public subnets (AZ A + AZ B)** | Internet Gateway, internet-facing ALB, frontend and backend target groups | Public entry point and path-based routing |
| **Amazon ECS Fargate** | Next.js (:3000), NestJS (:3001), FastAPI (:8000), each with 1 desired task | Application runtime |
| **Private DB subnets (AZ A + AZ B)** | Amazon RDS PostgreSQL (:5432), ECS database migration task | Persistent data and on-demand schema migration and seeding |
| **AWS Cloud Map** | `textile-lab.internal` private DNS | Internal discovery of `backend` and `ai` |
| **Security & Observability** | ECS execution roles, Secrets Manager, CloudWatch, security groups | Startup permissions, protected configuration, logs and metrics, traffic restriction |
| **External** | Groq LLM API, Terraform | Model inference over HTTPS 443. Terraform provisions and manages the infrastructure. |

**Connector legend:** solid lines are application and data traffic, dashed lines are CI/CD and infrastructure management, and dotted lines are security, configuration and monitoring.

### Network design

The VPC `10.20.0.0/16` covers two Availability Zones in **Asia Pacific (Singapore)**, with three subnet tiers per AZ.

| Tier | Subnets | Route table | Used by |
| --- | --- | --- | --- |
| **Public** | `textile-lab-public-a`, `textile-lab-public-b` | `textile-lab-public-rt` → Internet Gateway | ALB, ECS Fargate tasks (public IP, restricted security groups) |
| **Application (private)** | `textile-lab-app-a`, `textile-lab-app-b` | `textile-lab-app-rt` | Provisioned for a future private-task design; **not used** by running services |
| **Database (private)** | `textile-lab-db-a`, `textile-lab-db-b` | `textile-lab-db-rt` | RDS DB subnet group |

> **Design decision:** **Cost decision:** the running tasks sit in public subnets with public IPs and tightly scoped security groups, so the lab needs **no NAT Gateway**, which would otherwise be one of its biggest fixed costs. A production design would move tasks into the private application subnets and give them controlled egress, either a NAT Gateway or VPC endpoints.

### Services

| Service | Framework | Container port | ECS service | Desired tasks | Discovery name | Entry point |
| --- | --- | ---: | --- | ---: | --- | --- |
| Frontend | Next.js | 3000 | `textile-lab-frontend` | 1 | — | ALB default action |
| Backend | NestJS + Prisma | 3001 | `textile-lab-backend` | 1 | `backend.textile-lab.internal` | ALB listener rules (permitted API paths) |
| AI | FastAPI (Python) | 8000 | `textile-lab-ai` | 1 | `ai.textile-lab.internal` | Internal only, called by the backend |
| Migration | Prisma (one-off task) | — | *standalone task* | on demand | — | Manual `run-task` |

### Traffic matrix

| Source | Destination | Protocol / port | Purpose |
| --- | --- | --- | --- |
| Browser | ALB | HTTP 80 | Public lab access |
| ALB | Frontend | HTTP 3000 | Website (default listener action) |
| ALB | Backend | HTTP 3001 | Permitted public API routes |
| Frontend | Backend | HTTP 3001 | Server-side API calls via Cloud Map DNS |
| Backend | AI | HTTP 8000 | Internal requests authenticated with an API key |
| Backend / AI / migration | RDS | TCP 5432 | Persistence, product retrieval, schema migration |
| AI | Groq API | HTTPS 443 | LLM inference (when configured) |
| ECS tasks | AWS regional endpoints | HTTPS 443 | Image pulls, startup secrets, log delivery |

---

## Technology stack

| Layer | Technology | Responsibility |
| --- | --- | --- |
| Frontend | Next.js | Storefront and administration UI |
| Backend | NestJS, Prisma ORM | REST API, authentication, orders, business logic, schema migrations |
| AI service | FastAPI / Python | RAG, product retrieval, AI requests |
| LLM inference | Groq API | External language model inference |
| Database | Amazon RDS for PostgreSQL (`db.t4g.micro`) | Persistent application data |
| IaC | Terraform (S3 remote state) | Provisioning and lifecycle of AWS resources |
| Containers | Docker, Amazon ECR | Reproducible images and three private, immutable-tag repositories |
| Compute | Amazon ECS on AWS Fargate | Serverless container orchestration |
| Networking | VPC, subnets, route tables, IGW, security groups | Network isolation and controlled connectivity |
| Load balancing | Application Load Balancer | Public entry point, path-based routing, health checks |
| Service discovery | AWS Cloud Map (private DNS) | Name-based internal service resolution |
| Identity | IAM, AWS STS, GitHub OIDC provider | Keyless deployment and least-scope task roles |
| Secrets | AWS Secrets Manager | Database credentials, JWT and internal API secrets |
| Observability | Amazon CloudWatch | Container logs, ECS and ALB metrics |
| CI/CD | GitHub Actions | Three independent build-and-deploy workflows |
| Tooling | PowerShell, WSL Ubuntu, Docker Desktop, AWS CLI, Graphviz | Local development and operations |

---

## Infrastructure as Code

Terraform owns the network, platform and data layers. Resources are tagged consistently (`Project=textile-aws-lab`, `Environment=lab`, `ManagedBy=Terraform`), which makes cost tracking and cleanup easier to audit.

<details open>
<summary><b>Managed resource inventory</b> (from <code>terraform graph</code>)</summary>

| Domain | Terraform resources |
| --- | --- |
| **Network** | `aws_vpc.lab`, `aws_subnet.lab`, `aws_internet_gateway.lab`, `aws_route.public_internet`, `aws_route_table.{public, application, database}`, `aws_route_table_association.{public, application, database}` |
| **Security groups** | `aws_security_group.lab`, `aws_security_group.ecs_smoke`, and individual `aws_vpc_security_group_{ingress,egress}_rule` resources (`alb_public`, `internal`, `backend_https`, `ai_https`, `frontend_https`, `database_from_ecs_smoke`, `ecs_smoke_https`, `ecs_smoke_postgres`) |
| **Load balancing** | `aws_lb.lab`, `aws_lb_listener.http`, `aws_lb_listener_rule.{backend_public, backend_restricted}`, `aws_lb_target_group.{frontend, backend}` |
| **Containers** | `aws_ecr_repository.lab`, `aws_ecs_cluster.lab`, `aws_ecs_service.{frontend, backend, ai}`, `aws_ecs_task_definition.{frontend, backend, ai, migration, smoke}` |
| **Data** | `aws_db_subnet_group.lab`, `aws_db_instance.lab` |
| **Service discovery** | `aws_service_discovery_private_dns_namespace.lab`, `aws_service_discovery_service.{backend, ai}` |
| **Logging** | `aws_cloudwatch_log_group.{frontend, backend, ai}` |
| **Lookups** | `data.aws_caller_identity.current` |

</details>

**Design notes**

- **Individual security group rule resources** (`aws_vpc_security_group_*_rule`) rather than inline blocks, so each permitted flow is reviewed, diffed and changed on its own.
- **Two listener rules** on the HTTP listener: `backend_public` forwards permitted API paths to the backend, and `backend_restricted` keeps sensitive routes off the public entry point. Everything else falls through to the frontend.
- **`smoke` task definition with its own security group**, used to check network and database connectivity before the real services were deployed.
- **Clear ownership between infrastructure and releases:** Terraform creates the ECS services and initial task definitions, and GitHub Actions owns the *active* image revision. Lifecycle rules stop `terraform apply` from rolling back revisions deployed by CI/CD.
- **Bootstrap resources:** the GitHub OIDC provider, IAM roles and Secrets Manager secrets don't appear as managed resources in the captured graph. They are referenced, not created, by this configuration and are tracked separately for teardown.

![Terraform dependency graph](docs/architecture/terraform-dependencies.png)

<sub>Generated with <code>terraform graph | dot -Tsvg</code>. This is a dependency graph, not a runtime architecture diagram.</sub>

---

## CI/CD pipelines

Each service has its own workflow, triggered by changes to its own source path on `main` or run manually (`workflow_dispatch`). A frontend change never redeploys the backend or the AI service.

```text
.github/workflows/
├── deploy-frontend.yml   # Next.js  → textile-lab/frontend → textile-lab-frontend
├── deploy-backend.yml    # NestJS   → textile-lab/backend  → textile-lab-backend
└── deploy-ai.yml         # FastAPI  → textile-lab/ai       → textile-lab-ai
```

### Pipeline stages

1. **Checkout** the source.
2. **Build** the service's Docker image.
3. **Tag** it uniquely: `ci-<commit-sha>-<run-id>-<run-attempt>`. ECR repositories are **immutable**, so tags can never be overwritten.
4. **Authenticate** to AWS through GitHub OIDC (`AssumeRoleWithWebIdentity`).
5. **Push** the image to ECR.
6. **Render** the new task definition: read the live definition, swap in the new image, strip read-only fields.
7. **Register** a new task-definition revision.
8. **Update** the matching ECS service.
9. **Verify** that the service reaches a steady state *on the expected revision*, within a bounded wait.

### Keyless authentication (OIDC)

| Step | Actor | Action |
| :---: | --- | --- |
| 1 | GitHub Actions | Requests a signed, short-lived OIDC token from the GitHub OIDC issuer |
| 2 | GitHub Actions → AWS STS | Calls `AssumeRoleWithWebIdentity` for `textile-lab-github-actions-role` |
| 3 | AWS STS | Validates the role trust policy (issuer, audience, repository, branch) |
| 4 | AWS STS → GitHub Actions | Returns temporary AWS credentials scoped to the deployment policy |
| 5 | GitHub Actions → Amazon ECR | Authenticates Docker and pushes the versioned image |
| 6 | GitHub Actions → Amazon ECS | Registers the new revision and updates the matching service |

The deployment role (`textile-lab-github-actions-role`) trusts only this repository and branch. It is separate from the **ECS execution roles**, which ECS itself uses to pull images, read startup secrets and write logs.

### Recorded pipeline runs

| Workflow | Trigger | Result | Duration |
| --- | --- | --- | --- |
| Frontend | Push to `main` | Success | 4 m 19 s |
| Frontend | Manual | Success | 4 m 5 s |
| Backend | Push (improved stability verification) | Success | 11 m 34 s |
| AI | Push to `main` | Success | 5 m 8 s |
| Backend | Initial version | Failed: stability wait timeout | 11 m 57 s |

<sub>These durations are from individual historical runs, not benchmarks.</sub>

---

## Security design

| Control | Implementation |
| --- | --- |
| **No static cloud credentials in CI** | GitHub OIDC identity provider + STS temporary credentials, with trust scoped to repository and branch |
| **Separation of duties** | Deployment role (CI/CD) is separate from ECS execution roles (image pull, logs, secrets) |
| **Secrets management** | DB credentials, JWT secrets and the internal API key are injected from Secrets Manager at task startup. The RDS master password is managed in Secrets Manager. |
| **Database isolation** | RDS in private DB subnets. Port 5432 is reachable only from the backend, AI and migration workloads. |
| **Least-exposure routing** | ALB forwards only permitted API paths to the backend (`backend_public`) and keeps restricted routes off the public listener (`backend_restricted`) |
| **Service-to-service auth** | Backend → AI calls need an internal API key. Missing or invalid keys are rejected. |
| **Supply chain integrity** | Immutable ECR tags, with every release traceable to a commit and workflow run |
| **Environment isolation** | Separate repository, AWS account context and database from the commercial production system |
| **Resource governance** | Consistent `Project` / `Environment` / `ManagedBy` tags |

> **Security notice:** The lab's public endpoint uses **plain HTTP**. Don't enter real passwords, payment details or customer data into it.

---

## Observability and operations

| Signal | Where |
| --- | --- |
| Application logs | CloudWatch log groups `/ecs/textile-lab-frontend`, `/ecs/textile-lab-backend`, `/ecs/textile-lab-ai` |
| Orchestration events | ECS service event history (deployments, task placement, health) |
| Load balancer health | ALB target groups `textile-lab-frontend-tg` and `textile-lab-backend-tg` (IP targets, HTTP health checks) |
| Resource metrics | ECS service CPU and memory utilization, plus RDS CPU and connections |

**Right-sizing observation:** over a 3-hour window, the backend service averaged **under 1% CPU** (peak about 2.6%) and **about 5.8% memory**. That leaves plenty of headroom for load testing, or room to cut task sizes further.

<details>
<summary><b>Operational commands</b></summary>

```powershell
# Service health at a glance
aws ecs describe-services --cluster textile-lab-cluster `
  --services textile-lab-frontend textile-lab-backend textile-lab-ai `
  --query "services[].{Service:serviceName,Desired:desiredCount,Running:runningCount,Pending:pendingCount}" `
  --output table --profile textile-lab --region ap-southeast-1

# Latest orchestration events for a service
aws ecs describe-services --cluster textile-lab-cluster --services textile-lab-backend `
  --query "services[0].events[0:5].message" --output table `
  --profile textile-lab --region ap-southeast-1

# Tail application logs
aws logs tail "/ecs/textile-lab-backend" --since 30m --follow `
  --profile textile-lab --region ap-southeast-1
```

</details>

---

## Deployment evidence

Console snapshots captured on **30 November 2026**. Identifiers are redacted.

| | |
| :---: | :---: |
| **ECS cluster: 3 services, 3 running tasks, 0 pending** | **All services Active, 1/1 tasks, deployments Completed** |
| ![ECS cluster](docs/screenshots/01-ecs-cluster.png) | ![ECS services](docs/screenshots/02-ecs-services.png) |
| **Backend target health and CPU / memory utilization** | **RDS PostgreSQL `db.t4g.micro`: Available** |
| ![Backend health](docs/screenshots/03-backend-health.png) | ![RDS](docs/screenshots/04-rds-instance.png) |
| **Internet-facing ALB across 2 AZs, HTTP:80 listener with 3 rules** | **Frontend target group: 1 healthy IP target on :3000** |
| ![ALB](docs/screenshots/05-alb.png) | ![Frontend target group](docs/screenshots/06-frontend-target-group.png) |
| **Backend target group: 1 healthy IP target on :3001** | **VPC resource map: 6 subnets, 4 route tables, IGW** |
| ![Backend target group](docs/screenshots/07-backend-target-group.png) | ![VPC](docs/screenshots/08-vpc-resource-map.png) |
| **Cloud Map `textile-lab.internal`: `backend` and `ai` services** | **IAM OIDC identity provider for GitHub Actions** |
| ![Cloud Map](docs/screenshots/09-cloud-map.png) | ![OIDC](docs/screenshots/10-iam-oidc-provider.png) |

### Verification matrix

| Check | Status |
| --- | :---: |
| Three ECR repositories with immutable, versioned images | Verified |
| Three ECS services Active with steady state at 1/1 tasks | Verified |
| Frontend and backend ALB targets healthy | Verified |
| RDS instance available, application connected | Verified |
| Cloud Map DNS resolution for `backend` and `ai` | Verified |
| Backend → AI API-key authentication (valid accepted, invalid rejected) | Verified |
| Storefront and product pages served through the ALB | Verified |
| Automated deployment for all three services | Verified |
| End-to-end authenticated customer journey | Not yet verified |
| Payments, email OTP, social automations on AWS | Not yet verified |
| Load / performance testing | Planned |
| Backup restore and disaster recovery drill | Planned |

---

## Engineering challenges solved

| Problem | Root cause | Resolution |
| --- | --- | --- |
| Frontend service stuck at **0/1 tasks**, target group empty | ECS couldn't assume the task **execution role** | Fixed the role's trust policy, permissions and `iam:PassRole` for the deployment role, then redeployed |
| Backend pipeline **timed out** waiting for stability | The default ECS waiter was shorter than real rollout and health-check time | Replaced it with a bounded check that confirms the *expected revision* reached steady state |
| ECS update rejected: *AZ rebalancing does not support maximumPercent ≤ 100* | Deployment configuration incompatible with AZ rebalancing | Set the deployment to `minimumHealthyPercent=100` / `maximumPercent=200` |
| Terraform risked **reverting CI/CD-deployed revisions** | Two tools owned the same attribute | Defined ownership: Terraform manages infrastructure and GitHub Actions manages the active image revision |
| `terraform plan -out=…`: *too many arguments* in PowerShell | PowerShell argument parsing | Quoted the argument: `terraform plan "-out=lab.tfplan"` |
| Docker → ECR login failed in PowerShell | Native-command pipeline handling | Used a CMD-compatible login pipeline |
| `terraform graph \| dot` produced a syntax error | PowerShell pipeline encoding | Wrote the DOT file with CMD redirection, then rendered it separately |

> **Lesson:** find the failing layer first (identity → registry → task startup → network → target health → application → pipeline verification) before changing anything. Redeploying everything hides the real cause.

---

## Production readiness

This lab deliberately trades some production guarantees for lower cost and simplicity. The table separates **what is built** from **what production would need**. Items in the right-hand column are *not* claimed as implemented.

| Area | This lab | Production target |
| --- | --- | --- |
| Transport | HTTP-only ALB | HTTPS via ACM, HTTP→HTTPS redirect, custom domain |
| Task networking | Public subnets, public IPs, scoped SGs | Private app subnets with NAT Gateway or VPC endpoints |
| Availability | 1 task per service | ≥2 tasks across AZs with auto scaling |
| Database | Single-AZ RDS `db.t4g.micro` | Multi-AZ, tested backup/restore, PITR policy |
| CI quality gates | Build and deploy | Unit and integration tests, SAST, image scanning (Trivy), IaC scanning (Checkov), secret scanning (Gitleaks) |
| Releases | Rolling update, manual rollback | Automated rollback (ECS circuit breaker), approvals, blue/green |
| Migrations | Manual one-off ECS task | Gated migration step in the pipeline with compatibility checks |
| Secrets | Secrets Manager injection | Automatic rotation and access auditing |
| Monitoring | Logs, ECS/ALB metrics | Alarms, dashboards, tracing, SLOs, on-call runbooks |
| Edge security | Security groups | AWS WAF, CloudFront |
| Terraform | Single root config, S3 backend | Modules, state locking review, drift detection, plan-in-PR |

---

## Repository structure

```text
textile-automation-aws-deployment/
├── .github/workflows/
│   ├── deploy-frontend.yml
│   ├── deploy-backend.yml
│   └── deploy-ai.yml
├── frontend/                 # Next.js storefront and admin UI
├── backend/                  # NestJS API + Prisma schema and migrations
├── ai/                       # FastAPI RAG service
├── terraform/                # AWS infrastructure (VPC, ALB, ECS, RDS, ECR, Cloud Map, logs)
├── docs/
│   ├── architecture/
│   │   ├── aws-cloud-architecture.png
│   │   └── terraform-dependencies.png
│   ├── screenshots/
│   └── textile-aws-devops-learning-roadmap.md
├── .gitignore
└── README.md
```

---

## Getting started

> **Cost notice:** These steps create billable AWS resources. Check your account, region and profile before every command, and **never** point this configuration at a production account.

### Prerequisites

- AWS account with an IAM operator identity (MFA enabled) and an AWS CLI profile
- Terraform, Docker, AWS CLI v2, Git
- A fork or clone of this repository with GitHub Actions enabled

### 1. Bootstrap (one-time)

- An S3 bucket for Terraform remote state
- An IAM OIDC identity provider for `token.actions.githubusercontent.com`
- A deployment role trusted only by this repository and branch
- ECS task execution roles
- Secrets Manager entries for the database URL, JWT secret and internal AI API key

### 2. Provision infrastructure

```bash
cd terraform
terraform init
terraform fmt -check && terraform validate
terraform plan -out=lab.tfplan      # PowerShell: terraform plan "-out=lab.tfplan"
terraform apply lab.tfplan
```

### 3. Initialize the database

Run the standalone migration task once (and seed demo data only on a fresh lab database):

```bash
aws ecs run-task \
  --cluster textile-lab-cluster \
  --launch-type FARGATE \
  --task-definition <migration-task-family> \
  --network-configuration "awsvpcConfiguration={subnets=[<subnet-id>],securityGroups=[<sg-id>],assignPublicIp=ENABLED}"
```

### 4. Deploy the applications

Push a change under `frontend/`, `backend/` or `ai/` to `main`, or run a workflow manually from the **Actions** tab. Each workflow builds, pushes and rolls out only its own service.

> **Repository hygiene:** Never commit `*.tfstate`, `*.tfplan`, `.terraform/`, `.env` files or unredacted console screenshots.

---

## Cost and lifecycle

The lab was designed to run on AWS Free Plan credits:

- **No NAT Gateway**: tasks use public IPs with scoped security groups instead.
- **Fargate tasks with 1 desired task per service** and small CPU and memory allocations
- **Burstable `db.t4g.micro`** single-AZ RDS instance
- **Immutable, versioned images** in only three ECR repositories

> **Note:** Stopping ECS tasks alone doesn't stop charges. The ALB, RDS, public IPv4 addresses, storage and logs keep billing.

### Teardown checklist

1. Archive the evidence: screenshots, diagrams, documentation and any database export you want to keep.
2. Disable the deployment workflows so pushes can't redeploy into a decommissioned environment.
3. Review `terraform plan -destroy` against the **lab** account, region and state, then apply only after explicit approval.
4. Remove the bootstrap resources Terraform doesn't manage: OIDC provider, IAM roles and policies, secrets (mind their recovery windows), remaining ECR images, RDS snapshots and the state bucket.
5. Check Billing and Cost Management afterwards, and document how to rebuild.

---

## Roadmap

- [x] Terraform-managed VPC, ALB, ECS Fargate, RDS, ECR, Cloud Map, CloudWatch
- [x] Containerized Next.js, NestJS and FastAPI services
- [x] Keyless GitHub OIDC deployments for all three services
- [x] Architecture diagram and Terraform dependency graph
- [ ] HTTPS with ACM and a custom domain
- [ ] Unit and integration tests as a pipeline gate
- [ ] DevSecOps scanning: Gitleaks, Trivy, Checkov
- [ ] ECS deployment circuit breaker with automatic rollback
- [ ] CloudWatch alarms, dashboards and a defined SLO
- [ ] Private application subnets with VPC endpoints
- [ ] Terraform modules and plan-on-pull-request
- [ ] Backup restore and DR drill
- [ ] Kubernetes / GitOps track (Kind → EKS, Helm, Argo CD)

---

## Documentation

| Document | Description |
| --- | --- |
| [Learning roadmap & implementation record](docs/textile-aws-devops-learning-roadmap.md) | Full phase-by-phase record: concepts, decisions, evidence, troubleshooting and limitations |
| [Original application](https://github.com/DininduAkalanka/textile-automation-platform) | Application source and its production deployment integrations |
| [AWS Well-Architected Framework](https://docs.aws.amazon.com/wellarchitected/latest/framework/welcome.html) | Reference for the production-readiness gaps above |
| [GitHub Actions OIDC with AWS](https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws) | Keyless authentication pattern used by the pipelines |

---

<div align="center">

**Built by [Dinindu Akalanka](https://github.com/DininduAkalanka)**: cloud engineering and DevOps

<sub>AWS DevOps Learning Lab · Terraform · Docker · ECS Fargate · GitHub Actions</sub>

</div>
