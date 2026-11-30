# Textile Automation Platform
## AWS Cloud Deployment & DevOps Learning Roadmap

**Project type:** Independent cloud engineering and DevOps learning lab  
**Environment:** AWS Asia Pacific (Singapore), `ap-southeast-1`  
**Documentation snapshot:** 30 November 2026  
**Status:** Core cloud deployment and three automated application release pipelines completed; portfolio documentation in progress.

> This document records the work performed, the concepts learned, implementation evidence, known limitations and recommended next steps. It is not a production certification, a live infrastructure audit, or a substitute for the original Terraform configuration. The original commercial website and its deployment pipelines are outside the scope of this AWS lab.

---

## Contents

- [1. Project overview](#1-project-overview)
- [2. System architecture](#2-system-architecture)
- [3. Implementation roadmap](#3-implementation-roadmap)
- [4. Detailed learning and implementation phases](#4-detailed-learning-and-implementation-phases)
- [5. Complete operational flows](#5-complete-operational-flows)
- [6. Deployment evidence and results](#6-deployment-evidence-and-results)
- [7. Troubleshooting and lessons learned](#7-troubleshooting-and-lessons-learned)
- [8. Production readiness and limitations](#8-production-readiness-and-limitations)
- [9. Documentation and portfolio package](#9-documentation-and-portfolio-package)
- [10. Remaining learning roadmap](#10-remaining-learning-roadmap)
- [11. Cost and infrastructure lifecycle](#11-cost-and-infrastructure-lifecycle)
- [12. CV and interview preparation](#12-cv-and-interview-preparation)
- [13. Technical command reference](#13-technical-command-reference)
- [14. Official learning references](#14-official-learning-references)

## 1. Project overview

### Purpose

The project uses an existing multi-service textile e-commerce and business automation application to develop practical AWS, DevOps and cloud engineering skills. The objective was to provision an independent AWS environment, containerize and deploy the application services, initialize a separate database and automate application releases through GitHub Actions.

The commercial application remains hosted separately. No production deployment pipeline, DNS configuration, commercial database or live domain needed to be changed for the AWS learning project.

### Repositories and environment separation

| Environment | Repository / hosting | Purpose |
| --- | --- | --- |
| Original application | [textile-automation-platform](https://github.com/DininduAkalanka/textile-automation-platform) | Original application source and existing deployment integrations |
| Commercial production | Frontend on Vercel; backend and AI on Render; existing production database and Cloudflare DNS | Existing business website; outside lab scope |
| AWS lab | [textile-automation-aws-deployment](https://github.com/DininduAkalanka/textile-automation-aws-deployment) | Independent application deployment and infrastructure learning |

The AWS deployment repository was deliberately separated to prevent accidental changes to the existing production CI/CD workflows. Repository accessibility depends on its configured visibility and permissions.

### Technology stack

| Layer | Technology | Responsibility |
| --- | --- | --- |
| Frontend | Next.js | Storefront and administration UI |
| Backend | NestJS | REST APIs, authentication, orders and business logic |
| AI service | FastAPI / Python | RAG, product retrieval and AI requests |
| External inference | Groq LLM API | Language model inference when configured |
| Database | PostgreSQL / Amazon RDS | Persistent application data |
| ORM / migrations | Prisma | Backend database access and schema migrations |
| Local environment | Windows PowerShell, WSL Ubuntu, Docker Desktop | Development and infrastructure tooling |
| Infrastructure as Code | Terraform | AWS resource provisioning and management |
| Container packaging | Docker | Reproducible application images |
| Registry | Amazon ECR | Versioned container images |
| Orchestration | Amazon ECS with Fargate | Independent application services |
| Network | VPC, subnets, routes, security groups | Controlled resource connectivity |
| Application entry | Application Load Balancer (ALB) | Website and permitted API routing |
| Internal DNS | AWS Cloud Map | Service discovery |
| Identity | IAM, STS, GitHub OIDC | Temporary deployment credentials and permissions |
| Secrets | AWS Secrets Manager | Protected startup configuration |
| Monitoring | Amazon CloudWatch | Application logs and operational metrics |
| Release automation | GitHub Actions | Independent build-and-deploy workflows |

## 2. System architecture

### 2.1 End-to-end architecture

The following Mermaid diagram is a portable logical representation of the implemented learning environment. The separately created professional Eraser or Draw.io diagram can be exported to SVG and used in the portfolio. No external image is required to render this Markdown diagram on GitHub.

```mermaid
flowchart TB
    subgraph DEV[Development and release automation]
        direction LR
        D[Developer] --> GH[GitHub AWS lab repository]
        GH --> GA[GitHub Actions: frontend / backend / AI]
        GA --> BUILD[Docker build]
        TF[Terraform: infrastructure management]
    end
    subgraph AWS[AWS Cloud - Singapore]
        direction TB
        IAM[IAM role and OIDC trust]
        STS[AWS STS]
        ECR[Amazon ECR: three immutable repositories]
        ECSAPI[ECS API: register revision / update / verify]
        SM[Secrets Manager]
        CW[CloudWatch logs and metrics]
        CM[Cloud Map: private DNS]
        subgraph VPC[VPC 10.20.0.0/16 - two Availability Zones]
            IGW[Internet Gateway at VPC boundary]
            subgraph PUB[Public subnet group - restricted security groups]
                ALB[Internet-facing ALB :80]
                FE[Next.js task :3000]
                BE[NestJS task :3001]
                AI[FastAPI task :8000]
                ALB -->|Website target group| FE
                ALB -->|Permitted API target group| BE
                FE -->|Internal HTTP API| BE
                BE -->|Internal API key| AI
            end
            subgraph DB[Private database subnet group]
                RDS[(RDS PostgreSQL :5432)]
            end
            UNUSED[Private application subnets: unused by running services]
            MIG[Manual ECS migration task: on demand]
            BE -->|TCP 5432| RDS
            AI -->|TCP 5432| RDS
            MIG -->|TCP 5432| RDS
            IGW --- ALB
        end
    end
    U[Customers and administrators] -->|HTTP 80 - lab only| IGW
    AI -->|HTTPS 443| GROQ[External Groq LLM API]
    GA -.->|OIDC token| STS
    IAM -.->|Trust and permissions| STS
    STS -.->|Temporary credentials| GA
    BUILD -.->|Authenticated image push| ECR
    GA -.->|Authenticated deployment calls| ECSAPI
    ECSAPI -.->|Update matching service| FE
    ECSAPI -.->|Update matching service| BE
    ECSAPI -.->|Update matching service| AI
    FE -.->|Image pull| ECR
    BE -.->|Image pull| ECR
    AI -.->|Image pull| ECR
    TF -.->|Provision and manage| VPC
    FE -.->|DNS lookup| CM
    BE -.->|DNS lookup| CM
    SM -.->|Startup secrets| BE
    SM -.->|Startup secrets| AI
    FE -.->|Logs| CW
    BE -.->|Logs| CW
    AI -.->|Logs| CW
    ALB -.->|Metrics| CW
```

**How to read the diagram:** Solid links show application or network relationships; dashed links show deployment, identity, discovery or operational relationships. ECS execution roles authorize image retrieval, log delivery and startup secret retrieval. The ECS cluster, services and target groups are logical resources; the actual task network interfaces are located in the subnets. One desired task per service does not imply multi-AZ application redundancy.

### 2.2 Network communication

| Source | Destination | Protocol / port | Purpose |
| --- | --- | --- | --- |
| Browser | ALB | HTTP 80 | Public lab access |
| ALB | Frontend task | HTTP 3000 | Website routing |
| ALB | Backend task | HTTP 3001 | Permitted API routing |
| Frontend | Backend | HTTP 3001 | Internal server-side API calls |
| Backend | AI service | HTTP 8000 | Internal authenticated AI requests |
| Backend | RDS | TCP 5432 | Application persistence |
| AI service | RDS | TCP 5432 | Product retrieval |
| Migration task | RDS | TCP 5432 | Schema initialization and seeding |
| AI service | External Groq API | HTTPS 443 | LLM inference, when configured |
| ECS tasks | AWS regional services | HTTPS 443 | Image pulls, startup secrets and logs as permitted |

Cloud Map uses private DNS for discovery. It is not a proxy or an application data gateway. The network table reflects the deployment history and configuration excerpts; exact listener patterns, all security-group rules, and external inference behavior should be verified against the current source and AWS configuration before treating this as a definitive network specification.

### 2.3 Named lab resources

| Resource | Name / configuration |
| --- | --- |
| AWS CLI profile | `textile-lab` |
| Region | `ap-southeast-1` |
| VPC | `10.20.0.0/16` |
| ECS cluster | `textile-lab-cluster` |
| Frontend service | `textile-lab-frontend` |
| Backend service | `textile-lab-backend` |
| AI service | `textile-lab-ai` |
| ECR repositories | `textile-lab/frontend`, `textile-lab/backend`, `textile-lab/ai` |
| RDS instance | `textile-lab-postgres` |
| Database | `textile_lab_db` |
| Load balancer | `textile-lab-alb` |
| Private DNS namespace | `textile-lab.internal` |
| Deployment IAM role | `textile-lab-github-actions-role` |
| CloudWatch groups | `/ecs/textile-lab-frontend`, `/ecs/textile-lab-backend`, `/ecs/textile-lab-ai` |

Account IDs, credentials, secret values, database endpoints, public URLs and resource identifiers are deliberately excluded from this document.

## 3. Implementation roadmap

The 14-phase implementation sequence is reconstructed from the earlier learning roadmap and actual deployment history. It groups related work rather than asserting that every task was completed in strict chronological order.

| Phase | Learning / implementation area | Status |
| --- | --- | --- |
| 01 | Project planning and application discovery | Completed |
| 02 | AWS account, IAM and billing security | Core work completed |
| 03 | Local workstation and command-line tools | Completed |
| 04 | Terraform and AWS networking | Completed |
| 05 | Docker and Amazon ECR | Completed |
| 06 | Amazon RDS PostgreSQL | Completed |
| 07 | Database migration, seeding and secrets | Manual process completed |
| 08 | ECS Fargate application deployment | Completed |
| 09 | ALB, Cloud Map and internal connectivity | Completed |
| 10 | GitHub Actions and OIDC authentication | Completed |
| 11 | CloudWatch monitoring and troubleshooting | Fundamentals covered |
| 12 | Multi-service CI/CD automation | Three successful workflows |
| 13 | Professional documentation and portfolio | In progress |
| 14 | Infrastructure cleanup and recovery | Pending |

## 4. Detailed learning and implementation phases

### Phase 01 — Project planning and application discovery

**Goal:** Understand what must be deployed before designing infrastructure.

**Work performed:**

1. Identify the frontend, backend, AI service, database and supporting dependencies in the existing application.
2. Separate the AWS learning environment from the live business website.
3. Review service ports, environment variables, Dockerfiles and database migration requirements.
4. Prepare a local application environment and validate the multi-service stack.
5. Decide to use managed containers and a managed database rather than provisioning a full set of self-managed servers.

The earlier local preparation recorded a clean source checkout, Docker Compose validation, 13 Prisma migrations, demo seeding, an HTTP 200 API response and a database backup. These are historical local setup observations, not a current count of the AWS database contents.

**Concept learned:** Application discovery is the process of identifying dependencies, configurations and communication boundaries before infrastructure work begins. A cloud engineer should know what each service needs to start and operate.

**Outcome:** A clear three-service deployment design with separate persistent database storage.

### Phase 02 — AWS account, IAM and billing security

**Goal:** Establish controlled AWS access and a cost-conscious environment.

**Work performed:**

1. Use the AWS Free Plan for the temporary learning lab.
2. Configure IAM operator access and MFA.
3. Use the Singapore AWS region consistently.
4. Configure an AWS CLI profile and use temporary authentication.
5. Establish resource-specific IAM permissions and separate ECS execution roles.
6. Monitor credits and consider AWS Budgets notifications.

| Concept | Simple explanation |
| --- | --- |
| IAM user | Identity representing an operator |
| IAM role | Identity that an authorized principal or service can assume |
| Permission policy | Describes allowed or denied AWS actions |
| Trust policy | Specifies which principals may assume a role |
| MFA | An additional authentication factor |
| AWS STS | Supplies temporary AWS credentials |
| `iam:PassRole` | Allows a caller to pass a specific role to an AWS service |

**Important distinction:** The IAM role used by GitHub Actions authorizes deployment operations. ECS execution roles authorize container startup operations such as pulling images, retrieving configured secrets and delivering logs. These roles serve different purposes.

**Outcome:** Authentication and authorization were sufficient to provision and deploy the lab. Exact current budget thresholds and all IAM policy statements have not been independently audited.

### Phase 03 — Local DevOps workstation

**Goal:** Prepare the tools required to build, provision and troubleshoot the project.

**Tools used:** Windows PowerShell, WSL Ubuntu, AWS CLI, Terraform, Docker Desktop, Git and later Graphviz.

**Work performed:** Install/configure the tools, set the AWS profile and region, operate from the correct project directories and manage `.tf`, `.yaml`, JSON and Docker configuration files.

The original working Terraform directory was `C:\Users\dinin\devops-lab\textile-aws-infra`. The separate GitHub deployment working directory was `C:\Users\dinin\devops-lab\textile-automation-aws-deployment`.

**Concept learned:** A command executes within a specific shell, directory and environment. PATH, encoding, command-line argument parsing and cached credentials can affect the behavior of otherwise correct tools.

**Outcome:** A functioning workstation capable of provisioning infrastructure, building containers, operating AWS and generating documentation evidence.

### Phase 04 — Terraform and AWS networking

**Goal:** Create a reproducible cloud network and supporting resources using Infrastructure as Code (IaC).

**Work performed:**

1. Prepare Terraform configuration and AWS provider authentication.
2. Establish Terraform state storage using an S3 backend.
3. Provision VPC `10.20.0.0/16`.
4. Create public, private application and private database subnet groups spanning two Availability Zones (six subnets total in recorded outputs).
5. Configure Internet Gateway, route tables and subnet associations.
6. Configure security groups and specific ingress/egress rules for required communication.
7. Use Terraform plan/apply and inspect resource outputs.
8. Generate a dependency graph to support documentation.

| AWS concept | Simple explanation |
| --- | --- |
| VPC | Isolated network in AWS |
| CIDR | Range of IP addresses available to the network |
| Subnet | A smaller address range inside the VPC, in one AZ |
| Availability Zone | A distinct infrastructure location within a region |
| Internet Gateway | VPC attachment enabling internet connectivity for appropriately routed resources |
| Route table | Rules selecting the destination for network traffic |
| Security group | Stateful resource-level traffic filter |
| Terraform state | Records the relationship between declared and managed resources |

**Design decision:** Running ECS tasks use public subnets, public IPs and restricted security groups for a cost-conscious lab. Private application subnets were provisioned but are not used by the running application services. RDS uses its database subnet group. A production design would generally prefer private application tasks with appropriate egress connectivity.

**Outcome:** A functioning AWS network and repeatable resource configuration. The precise S3 locking settings, retention policies and bootstrap recovery procedure remain to be verified.

### Phase 05 — Docker and Amazon ECR

**Goal:** Package each application service and store its image in a private registry.

**Work performed:**

1. Prepare independent Docker builds for Next.js, NestJS and FastAPI.
2. Validate local container behavior and service dependencies.
3. Create three private ECR repositories.
4. Authenticate Docker to ECR and push the initial images.
5. Use immutable repository tags and later generate unique CI/CD image versions.

**Concepts:** A Dockerfile is a build recipe; an image is the packaged software; a container is a running instance of that image. ECR stores the images, while ECS runs containers from them.

The initial frontend repository was empty. After building and pushing the frontend, the `lab-v1` image became visible in ECR. The screenshot included an image index, an image and a supporting manifest entry; these should not be confused with three separate frontend release versions.

**Outcome:** Images were available for all three application services, allowing independent deployments.

### Phase 06 — Amazon RDS PostgreSQL

**Goal:** Create a persistent database independent of application container lifecycles.

**Work performed:**

1. Provision the `textile-lab-postgres` RDS instance.
2. Configure its database subnet group.
3. Restrict database network access to the necessary lab workloads.
4. Establish the `textile_lab_db` database and application credentials.
5. Connect the backend and AI service using protected database configuration.

**Concept learned:** A container can be replaced during deployment; persistent application data should remain in a separate storage layer. A managed relational database reduces the operational burden of self-hosting PostgreSQL but still requires access control, backups and recovery planning.

**Outcome:** RDS connectivity and application use were established. The current backup retention, encryption configuration and any Multi-AZ replication settings were not independently verified.

### Phase 07 — Database migration, demo seeding and Secrets Manager

**Goal:** Initialize the schema and protect application credentials.

**Work performed:**

1. Build a migration-capable backend image.
2. Create a standalone ECS Fargate migration task definition.
3. Retrieve appropriate database credentials through secret references.
4. Run migrations and initialize demonstration data.
5. Configure protected startup secrets for application services.

```mermaid
flowchart LR
    A[Prisma migration files] --> B[Manual ECS migration task]
    S[Secrets Manager] -.-> B
    B --> C[Apply schema migrations]
    C --> D[Seed demo data if explicitly enabled]
    D --> E[(AWS RDS)]
    E --> F[Task exits]
```

**Migration vs seeding:** A migration changes the database schema; seeding inserts initial or demo records. Seeding is not a normal requirement for every release and should never be run blindly against a live business database.

**Secrets:** Database credentials, JWT signing secrets and internal API authentication keys are examples of values that should remain protected. Never embed them in GitHub, an architecture diagram or a public screenshot.

**Outcome:** Manual migration and seeding were completed. Database migrations are not automatically integrated into the CI/CD release workflows.

### Phase 08 — Amazon ECS Fargate deployment

**Goal:** Run the application images as independent managed cloud services.

**Work performed:**

1. Create the ECS cluster and task definitions.
2. Configure container image references, ports, resource allocations, execution roles, environment variables and log groups.
3. Deploy the backend and AI services, then deploy the frontend.
4. Establish one desired task per application service.
5. Resolve startup failures and confirm ECS service deployment completion.

| ECS term | Simple explanation |
| --- | --- |
| Cluster | Logical grouping of workloads |
| Task definition | Blueprint describing how a container workload runs |
| Task | Running instance of a task definition |
| Service | Maintains desired task capacity and manages deployment updates |
| Fargate | Managed container compute capacity without user-managed EC2 workers |
| Execution role | AWS permissions used by ECS for image pulls, logs and configured startup secrets |

| Service | Framework | Port | Desired tasks |
| --- | --- | ---: | ---: |
| Frontend | Next.js | 3000 | 1 |
| Backend | NestJS | 3001 | 1 |
| AI | FastAPI / Python | 8000 | 1 |

**Outcome:** All three services were deployed. Frontend startup initially failed because ECS could not assume its execution role; after IAM corrections and redeployment, the frontend reached a successful deployment state.

### Phase 09 — Application Load Balancer, Cloud Map and connectivity

**Goal:** Make the AWS lab application reachable and allow services to communicate without hardcoded task IPs.

**Work performed:**

1. Create an internet-facing ALB with an HTTP listener on port 80.
2. Create frontend and backend target groups using the application ports.
3. Configure path-based routing, including restricted backend routes.
4. Attach ECS services to the appropriate target groups and configure health checks.
5. Configure Cloud Map private DNS discovery for the backend and AI services.
6. Protect backend-to-AI requests using an internal API key.
7. Validate application connectivity and open the AWS-hosted storefront and product page.

**Why Cloud Map?** ECS tasks may receive new IP addresses when replaced. A private service name lets a client resolve the current task address rather than depending on a fixed IP.

```text
backend.textile-lab.internal
ai.textile-lab.internal
```

**Outcome:** The AWS-hosted application was opened successfully. Prior internal AI authentication and product retrieval tests were reported successful. The external website uses HTTP, so it should not be used for real passwords, payment details or sensitive data.

### Phase 10 — GitHub Actions and OIDC authentication

**Goal:** Allow GitHub Actions to deploy the lab using short-lived AWS credentials without permanent AWS access keys stored in GitHub.

**Work performed:**

1. Create a separate AWS deployment GitHub repository.
2. Commit the reviewed Terraform configuration and application source as appropriate.
3. Configure the GitHub OIDC identity provider in IAM.
4. Establish repository/branch trust restrictions for the lab deployment role.
5. Create the `textile-lab-github-actions-role` and its deployment policy.
6. Configure the GitHub Actions AWS credential step using OIDC.
7. Successfully deploy the frontend manually and through a push-triggered workflow.

```mermaid
sequenceDiagram
    participant G as GitHub Actions
    participant I as GitHub OIDC issuer
    participant S as AWS STS
    participant E as Amazon ECR
    participant C as Amazon ECS
    G->>I: Request OIDC identity token
    I-->>G: Short-lived OIDC token
    G->>S: AssumeRoleWithWebIdentity
    Note over S: Evaluate IAM role trust conditions
    S-->>G: Temporary AWS credentials
    G->>E: Authenticate and push image
    G->>C: Register revision and update service
```

**Outcome:** Keyless GitHub-to-AWS deployment worked. Exact current role permissions should still be reviewed for least privilege before reuse in a different environment.

### Phase 11 — CloudWatch and troubleshooting

**Goal:** Diagnose application behavior and deployment failures using operational evidence.

**Work performed:** Configure application log groups, inspect NestJS startup logs, review ECS service events and investigate deployment stability and load balancer issues.

CloudWatch log group names:

```text
/ecs/textile-lab-frontend
/ecs/textile-lab-backend
/ecs/textile-lab-ai
```

**Concept learned:** Logs explain events inside an application; metrics measure resource behavior; health checks determine whether targets are suitable for serving traffic; service events explain orchestration activity.

**Outcome:** CloudWatch fundamentals and real deployment troubleshooting were exercised. Advanced alerting, dashboards, tracing and comprehensive SRE monitoring were not implemented or verified.

### Phase 12 — Multi-service CI/CD automation

**Goal:** Independently automate application releases when relevant code changes are pushed.

The lab uses three GitHub Actions workflows:

```text
.github/workflows/
├── deploy-frontend.yml
├── deploy-backend.yml
└── deploy-ai.yml
```

Each workflow follows the same basic release pattern:

1. Trigger manually or on a relevant push to `main`.
2. Check out source code.
3. Build the relevant Docker image.
4. Generate a unique image tag using commit/workflow-run information.
5. Authenticate with AWS using OIDC.
6. Log in to ECR and push the new image.
7. Read the current service task definition.
8. Update the matching container image reference and remove read-only task-definition fields.
9. Register a new ECS task-definition revision.
10. Update the corresponding ECS service.
11. Verify deployment stability and the expected task-definition revision.
12. Report success or failure.

```mermaid
flowchart LR
    P[Git push / manual run] --> T{Changed paths}
    T --> F[Frontend workflow]
    T --> B[Backend workflow]
    T --> A[AI workflow]
    F --> X[Build corresponding image]
    B --> X
    A --> X
    X --> O[Authenticate using OIDC]
    O --> E[Push versioned image to ECR]
    E --> R[Register ECS revision]
    R --> S[Update matching service]
    S --> V{Expected revision stable?}
    V -->|Yes| OK[Successful release]
    V -->|No| FAIL[Report failure / investigate]
```

**Image versioning:** Repositories are immutable, so release workflows must generate new unique tags instead of overwriting existing tags. The shared workflow examples used a format such as `ci-<commit>-<run-id>-<attempt>`.

**Terraform ownership:** Terraform manages infrastructure; GitHub Actions manages the active application release. The lab adjusted Terraform lifecycle behavior to avoid reverting CI/CD-managed task-definition revisions during later infrastructure updates. This separation also means task-definition infrastructure changes must be coordinated with the release process rather than silently ignored.

**Deployment stability:** The backend workflow initially exceeded the default ECS stability waiter. After logs and service state showed the application had started and eventually stabilized, the verification logic was improved and a subsequent workflow passed.

**Outcome:** Successful automated deployments for all three services. The workflows primarily automate builds and delivery/deployment; comprehensive test and security gates remain future work. Do not claim full production-grade CI validation solely because the deployment pipeline passed.

### Phase 13 — Documentation and portfolio

**Goal:** Present the work accurately, concisely and professionally.

Completed or available: Terraform dependency diagram, professional architecture diagram drafts, historical deployment screenshots and successful GitHub Actions evidence.

Remaining: finalize one professional architecture visual, collect and redact selected screenshots, complete the GitHub README and portfolio case study, prepare CV text and optionally record a short demonstration.

The project does not require a large academic dossier or numerous redundant diagrams. One well-designed architecture diagram, one concise README, a case study and a small evidence collection are sufficient.

### Phase 14 — Cleanup and recovery

**Goal:** Understand the complete infrastructure lifecycle and preserve the project without unnecessary ongoing cloud cost.

This phase is pending. It includes evidence preservation, backup decisions, reviewing a destruction plan, removing only approved lab resources, checking manually created resources and documenting reconstruction requirements.

Do not delete the AWS environment before collecting the desired evidence and making an explicit decision to stop using it.

## 5. Complete operational flows

The architecture can be understood as three separate processes:

| Process | Flow | Result |
| --- | --- | --- |
| Infrastructure provisioning | Terraform configuration → AWS APIs → provisioned resources | A cloud environment exists |
| Application release | GitHub → Actions → Docker build → ECR → ECS revision/update → verification | A new application version runs |
| Application traffic | User → ALB → frontend/backend → database or AI → external inference as needed | The application serves requests |

### Example: customer product browsing

A browser requests the lab website via the ALB. The frontend returns the storefront; permitted API requests reach the backend through ALB routing, and server-side frontend calls can use internal DNS. The backend retrieves persistent data from RDS and returns the response. Not every request requires AI.

### Example: AI product assistance

```mermaid
sequenceDiagram
    participant U as User / frontend
    participant B as NestJS backend
    participant A as FastAPI AI service
    participant P as RDS PostgreSQL
    participant G as External Groq API
    U->>B: Request AI assistance
    B->>A: Internal authenticated request
    A->>P: Retrieve relevant product data
    P-->>A: Retrieved context
    opt LLM inference configured and required
        A->>G: HTTPS inference request
        G-->>A: Model response
    end
    A-->>B: AI result
    B-->>U: Application response
```

RAG (retrieval-augmented generation) uses relevant retrieved information to inform model output. It does not guarantee that all generated answers are correct. The diagram is conceptual; exact retrieval algorithms, prompts and fallback behavior require the AI source code for verification.

## 6. Deployment evidence and results

### GitHub Actions successful runs

The following durations were shown in the supplied GitHub Actions screenshot. They are individual historical workflow durations, not benchmark averages or current deployment timings.

| Workflow | Recorded result | Duration |
| --- | --- | --- |
| Frontend — automatic push | Successful | 4 min 19 sec |
| Backend — improved stability verification | Successful | 11 min 34 sec |
| AI — automated deployment | Successful | 5 min 8 sec |
| Frontend — manual deployment | Successful | 4 min 5 sec |
| Backend — initial deployment workflow | Failed during stability wait | 11 min 57 sec total |

### Verification matrix

| Check | Historical evidence / status |
| --- | --- |
| ECR frontend image exists | Screenshot of `lab-v1` image index |
| ECR repositories | Three private repositories, immutable tags shown |
| ECS frontend deployment | Successful deployment completion screenshot |
| Backend application startup | NestJS startup and listening logs |
| Backend deployment state | Desired 1, running 1, pending 0, rollout completed |
| AI deployment | Successful GitHub Actions workflow |
| AWS storefront and product page | Browser screenshot of ALB-hosted product detail |
| Internal AI authentication and retrieval | Earlier tests reported successful; prior recap recorded rejection of missing/invalid keys and successful retrieval |
| Terraform dependency graph | Generated SVG opened in browser |
| All three automatic deployment pipelines | Successful workflow runs shown |
| End-to-end authenticated customer journey | Not independently verified |
| Payments, email OTP and social automation in AWS | Not independently verified |
| Load/performance testing | Not performed |
| Backup restoration and disaster recovery | Not tested |

No current AWS account or live endpoint was queried while preparing this document. These are records of the previously observed results.

## 7. Troubleshooting and lessons learned

| Problem / symptom | Diagnosis or observation | Resolution / lesson |
| --- | --- | --- |
| Terraform plan: too many command-line arguments | PowerShell argument handling | Quote `-out=filename.tfplan`; use the correct shell syntax |
| ECR login failed in PowerShell | Native-command piping problem was suspected | Used CMD-compatible login pipeline |
| ECR frontend repository initially empty | Image had not yet been pushed | Build, tag and push frontend image |
| ECS update rejected: AZ Rebalancing does not support maximumPercent <= 100 | Incompatible deployment configuration | Correct deployment percentages; frontend configuration used 100/200 |
| Frontend service 0/1 tasks and target group had no targets | ECS could not launch a task due to role assumption failure | Correct execution role trust, permissions and PassRole access; redeploy |
| Git commit: author identity unknown | Git identity not configured | Configure repository-local user name and email; commit again |
| Git push: main refspec did not match | No successful initial commit | Create initial commit before pushing |
| Git add: backend path did not match | Backend source directory not present in deployment repository | Correct source layout before staging the intended files |
| Terraform could conflict with GitHub ECS revisions | Two automation tools can own the same release attribute | Define infrastructure and release ownership clearly |
| Backend CI/CD stability waiter timed out | Deployment took longer than the waiter allowed; later ECS state was stable | Investigate logs and service events; improve bounded verification |
| Next.js invalid server reference log | Malformed or incompatible request; source not confirmed | Record and investigate if recurrent; do not assume an attack or application-wide failure |
| Terraform graph showed no resources | Wrong working directory | Run from the actual Terraform directory |
| AWS cached credentials expired | Temporary login session had expired | Reauthenticate the appropriate AWS profile |
| AWS CLI `_awscrt` DLL import blocked | Windows application-control policy blocked a dependency | Official AWS CLI repair/update was recommended; do not disable security controls |
| `dot` not recognized | Graphviz executable missing from PATH | Add installed Graphviz bin directory to current PATH |
| Graphviz syntax error near `digraph` | Native pipeline or encoding issue suspected | Generate DOT file via CMD redirection, then render it separately |

The most useful troubleshooting principle is to identify the failing layer before making changes: identity, registry, task startup, network, target health, application logs or CI/CD verification. Avoid rebuilding or redeploying all services when evidence points to a specific layer.

## 8. Production readiness and limitations

The AWS lab demonstrates a functional deployment architecture and practical automation, but is intentionally cost-conscious and not certified as production-ready.

| Area | Implemented lab | Recommended production practice (not claimed as implemented) |
| --- | --- | --- |
| Public transport | HTTP-only ALB | HTTPS with ACM and secure DNS |
| ECS networking | Public-IP tasks, restricted security groups | Private tasks with appropriate controlled egress |
| Availability | One desired task per service | Multiple tasks across AZs, tested health and recovery |
| Database | Managed RDS PostgreSQL | Appropriate backup policy, restore tests, redundancy when justified |
| CI/CD | Independent build/deploy workflows | Unit/integration tests, security scans, approvals where required |
| Identity | OIDC and IAM roles | Continuous least-privilege review and controlled release permissions |
| Secrets | Secrets Manager startup configuration | Rotation and secret-access auditing |
| Monitoring | Application logs and deployment events | Alarms, dashboards, tracing, SLOs and incident response |
| Migrations | Manual standalone task | Controlled migration workflow, compatibility checks and recovery plan |
| Storage | Persistent database | Verify persistent object storage for uploads if required |
| Scaling | Fixed desired capacity | Workload-based scaling where needed |
| Terraform | Infrastructure configuration and S3 state backend | Review locking, state access, module boundaries and drift |
| Recovery | Not tested | Tested backup/restore and infrastructure recovery |

Do not add WAF, CloudFront, EKS, NAT Gateway, Redis instances, autoscaling, Multi-AZ replication or other infrastructure to an **as-built** diagram unless verified. The local application may support Redis, but the available lab evidence does not establish a deployed Redis instance. The diagram and README should not imply that proposed production components already exist.

## 9. Documentation and portfolio package

### Recommended deliverables

- [x] Core implementation and deployment evidence available in the conversation.
- [x] Terraform infrastructure dependency graph generated.
- [x] Professional architecture diagram created; final technical refinements recommended.
- [ ] Final exported SVG/PNG placed in the repository.
- [ ] Select and redact AWS and GitHub screenshots.
- [ ] Publish final GitHub README.
- [ ] Publish portfolio project case study.
- [ ] Finalize CV project entry.
- [ ] Optional LinkedIn showcase and short screen recording.
- [ ] Complete infrastructure lifecycle documentation.

### One primary architecture diagram

**Recommended title:** Textile Automation Platform — AWS Cloud Architecture & CI/CD Automation.

Use a landscape layout with official AWS architecture icons, a prominent title, clear directional arrows and a concise legend. Correct the OIDC flow (STS returns credentials to GitHub Actions), position the Internet Gateway at the VPC boundary, and separate database links from external Groq links. Label the application tasks as running in public subnets, and identify the environment as a learning lab.

Use SVG for GitHub and portfolio websites, PNG for LinkedIn and presentations, and keep an editable Eraser or Draw.io source. This Markdown contains Mermaid source; it does not bundle the previous SVG or screenshot files.

### Essential screenshots

For the public portfolio use only the most informative evidence. The rest can be stored in a private or reviewed documentation folder.

| Priority | Screenshot | Suggested filename |
| --- | --- | --- |
| Essential | ECS cluster showing all three running services | `01-ecs-services.png` |
| Essential | GitHub Actions successful frontend/backend/AI runs | `02-github-actions.png` |
| Essential | AWS-hosted storefront or product detail | `03-working-application.png` |
| Essential | ECR repositories and versioned images | `04-ecr-images.png` |
| Useful | Healthy frontend and backend targets | `05-target-health.png` |
| Useful | VPC resource map | `06-vpc-resource-map.png` |
| Useful | RDS instance status | `07-rds-status.png` |
| Useful | CloudWatch successful startup logs | `08-cloudwatch.png` |
| Optional | ECS revisions, ALB routing, Cloud Map and OIDC setup | Descriptive names |
| Optional | Terraform apply evidence and dependency graph | `terraform-dependencies.svg` |

Use actual screenshots from this lab, not examples from AWS documentation. Redact account IDs, public endpoints/IPs where unnecessary, credentials, secret values, sensitive environment variables, personal details and customer data. Review Terraform files for hardcoded secrets before publication; never upload state files or saved plan files.

### Suggested repository structure

```text
textile-automation-aws-deployment/
├── .github/workflows/
│   ├── deploy-frontend.yml
│   ├── deploy-backend.yml
│   └── deploy-ai.yml
├── frontend/
├── backend/
├── ai/
├── terraform/
├── docs/
│   ├── architecture/
│   │   └── aws-cloud-architecture.svg
│   ├── screenshots/
│   └── textile-aws-devops-learning-roadmap.md
├── README.md
└── .gitignore
```

This is a recommended documentation layout, not an assertion that every directory/file currently exists. Keep the detailed learning record in `docs/` and use a shorter overview as the repository's main README.

### Recommended README structure

1. Project title and concise overview.
2. Main architecture diagram.
3. Technology stack and component responsibilities.
4. Infrastructure provisioning and application deployment flow.
5. CI/CD workflow results and selected screenshots.
6. Security design and cost-conscious lab decisions.
7. Troubleshooting and lessons learned.
8. Scope, limitations and future improvements.
9. Documentation links and safe local setup guidance.

### Optional two-minute demonstration

| Time | Content |
| --- | --- |
| 0:00–0:10 | Title and architecture |
| 0:10–0:30 | Terraform and VPC |
| 0:30–0:45 | ECR and running ECS services |
| 0:45–1:10 | Three GitHub Actions pipelines |
| 1:10–1:25 | RDS, target health and CloudWatch |
| 1:25–1:50 | Safe demonstration of AWS storefront browsing |
| 1:50–2:00 | Engineering achievements and conclusion |

Record without showing passwords, real login details or payment information. Avoid using real customer data in the HTTP-only lab.

## 10. Remaining learning roadmap

### Broader original learning areas

The broader roadmap discussed cloud engineering, DevSecOps, SRE, platform engineering and advanced orchestration. The comparison below is a thematic reconstruction; exact original wording and phase numbering were not fully recoverable.

| Learning area | Progress |
| --- | --- |
| Security and workstation setup | Completed core work |
| Application discovery | Covered |
| Linux fundamentals | Practical basics covered |
| Docker | Completed core work |
| Cloud networking | Completed core work |
| Terraform | Completed core work |
| EC2 | Not separately implemented |
| ECR | Completed |
| RDS | Completed |
| ECS Fargate | Completed |
| ALB and HTTPS | ALB completed; HTTPS deferred |
| S3 | Remote state covered; application object storage not verified |
| CI/CD automation | Three successful pipelines |
| DevSecOps | Identity/secrets covered; automated security checks pending |
| Observability | CloudWatch fundamentals covered |
| SRE | Health verification and incident diagnosis covered |
| Performance engineering | Not implemented |
| Disaster recovery | Not tested |
| Platform engineering | Foundations covered |
| Portfolio and documentation | Current phase |
| Kubernetes / EKS / GitOps | Optional, deferred |

### Recommended next learning sequence

| Order | Topic | Practical learning exercise |
| --- | --- | --- |
| 1 | Complete portfolio documentation | Finalize diagram, README, screenshots and CV entry |
| 2 | Automated testing | Add suitable unit tests and CI validation before any deploy stage; start locally |
| 3 | DevSecOps | Learn Gitleaks, Trivy and Checkov on authorized lab source and images; do not publish findings containing secrets |
| 4 | Advanced Terraform | Modules, variable validation, remote state and locking, controlled plans, infrastructure/release ownership |
| 5 | Observability | Understand logs, metrics and alerts; experiment with local Prometheus/Grafana if needed |
| 6 | SRE | Define a meaningful service-level indicator and objective; practice incident response and rollback in a safe environment |
| 7 | Kubernetes | Use Kind or Minikube locally before considering EKS |
| 8 | GitOps and platform engineering | Reusable workflows, Helm, Argo CD and repeatable developer tooling |
| 9 | AWS certification | Use official exam guides and training; prioritize Solutions Architect – Associate, with Cloud Practitioner first if a free voucher is obtained |

Most next-stage exercises can be started locally without provisioning more AWS services. AWS certification exam fees and cloud promotional credits are separate under the standard AWS promotional terms; verify any student voucher and exam discount eligibility directly with AWS before relying on them.

## 11. Cost and infrastructure lifecycle

### Recorded billing snapshot

| Item | Historical observation |
| --- | --- |
| Account plan | FREE |
| Account status | ACTIVE at time of screenshot |
| Issued credits | USD 140.00 |
| Remaining credits | Approximately USD 139.73 |
| Recorded plan expiration | 23 February 2027 |

These values came from the historical billing/CLI screenshot; they are not a live balance. Credit expiration dates and the Free Plan expiration date may differ. Do not assume that remaining credits permit continued Free Plan operation after the plan expires. Check Billing and Cost Management and the current AWS Free Tier terms before making decisions about the account. Do not upgrade to a paid cloud plan just for this learning exercise unless you deliberately accept the billing implications.

### Safe cleanup plan — not executed

1. Preserve reviewed source, diagram exports, screenshots and the learning record.
2. Decide whether any demo database backup or image artifacts are required for future recovery.
3. Disable or adjust automatic deployment workflows if the environment is being decommissioned, to avoid unintended deployment attempts.
4. Review the Terraform destruction plan against the exact lab AWS account, region and state. Do not apply it unless the environment is explicitly approved for removal.
5. Identify resources outside the Terraform state, including manually created IAM roles/policies, secrets, ECR images, log groups and state bootstrap resources.
6. Account for RDS final snapshots, deletion protection, non-empty ECR repositories, secret recovery windows and S3 state preservation.
7. After approved cleanup, verify remaining resources and billing; document how the environment could be rebuilt.

Stopping ECS tasks alone does not necessarily eliminate all charges because ALB, database, storage, IP addresses and other resources may remain. Never run a destruction command against the original production environment.

## 12. CV and interview preparation

### Portfolio project summary

**AWS Cloud Deployment & Multi-Service CI/CD Automation — Textile Automation Platform**

Designed and implemented an independent AWS deployment lab for a multi-service e-commerce application. Provisioned the cloud infrastructure using Terraform, packaged Next.js, NestJS and FastAPI services with Docker, and deployed them to ECS Fargate using RDS PostgreSQL, ALB and Cloud Map. Automated independent application releases through GitHub Actions with OIDC-based temporary AWS credentials and immutable ECR image tags. Diagnosed IAM and deployment stability issues using ECS service events and CloudWatch logs. The project demonstrates practical cloud engineering and DevOps fundamentals in a cost-conscious learning environment.

### Suggested CV entry

- Provisioned AWS infrastructure using Terraform, including VPC networking, ECS Fargate, Application Load Balancer and RDS PostgreSQL.
- Implemented three independent GitHub Actions deployment workflows for Next.js, NestJS and FastAPI using Docker, immutable ECR images and OIDC-based authentication.
- Configured Cloud Map service discovery, IAM execution roles, Secrets Manager startup configuration and CloudWatch logging.
- Diagnosed and resolved IAM role-assumption failures and ECS deployment-stability issues using service events and application logs.

Use these statements to describe your own contributions only where supported by actual work and repository history. Do not claim sole ownership of the original team application or unimplemented production security features.

### Interview questions and simple answers

| Question | Answer |
| --- | --- |
| Why Terraform? | It makes infrastructure repeatable, reviewable and version-controlled instead of relying entirely on manual console changes. |
| Why ECS Fargate instead of EC2? | It runs containers without needing to maintain the underlying worker servers, simplifying the lab. |
| What is the difference between ECR and ECS? | ECR stores images; ECS manages running container workloads. |
| Why separate CI/CD pipelines? | Each service can release independently when its own source changes. |
| Why use OIDC? | It enables temporary AWS credentials without storing long-lived AWS access keys in GitHub. |
| What is an ECS execution role? | It gives ECS the permissions needed for startup operations such as image pulls, logs and configured secrets. |
| Why use RDS? | It provides managed, persistent PostgreSQL storage independent of application container replacements. |
| What is the ALB's role? | It receives application requests, applies routing rules and forwards traffic to healthy targets. |
| Why Cloud Map? | It resolves service names to current task addresses for internal communication. |
| How are internal AI requests protected? | The backend authenticates requests to the AI service using an internal API key, alongside network controls. |
| What was your hardest deployment problem? | Frontend task startup initially failed because ECS could not assume the execution role; later, backend CI/CD timed out while waiting for stability. Both were investigated with targeted evidence. |
| Is the AWS lab production-ready? | No. It is a working learning environment. HTTPS, redundancy, security gates, recovery tests and other hardening remain separate improvements. |

## 13. Technical command reference

Commands are examples for the existing lab and are not meant to be rerun indiscriminately. Confirm the correct account, region, directory and authorization before using any command. The following routine inspection commands do not create new infrastructure; AWS API calls may still be subject to normal AWS service policies.

### AWS authentication and identity

```powershell
aws login --profile textile-lab
$env:AWS_PROFILE = "textile-lab"
$env:AWS_REGION = "ap-southeast-1"
aws sts get-caller-identity --profile textile-lab
```

The `aws login` command applies to the CLI authentication method used in this lab. If a different authentication method was configured, use the appropriate sign-in procedure. Do not publish the identity output without review.

### Terraform inspection and validation

```powershell
cd C:\Users\dinin\devops-lab\textile-aws-infra
terraform fmt -check
terraform validate
terraform state list
terraform graph
```

The typical provisioning sequence is `terraform init` → `terraform plan` → review → `terraform apply` only when authorized. In PowerShell, quote the plan output argument, for example `terraform plan "-out=lab.tfplan"`. Saved plans and state may contain sensitive information; do not commit them. No apply is needed for the current documentation task.

### ECS service status and events

```powershell
aws ecs describe-services --cluster textile-lab-cluster --services textile-lab-frontend textile-lab-backend textile-lab-ai --profile textile-lab --region ap-southeast-1 --query "services[].{Service:serviceName,Desired:desiredCount,Running:runningCount,Pending:pendingCount}" --output table
```

```powershell
aws ecs describe-services --cluster textile-lab-cluster --services textile-lab-backend --profile textile-lab --region ap-southeast-1 --query "services[0].events[0:5].message" --output table
```

### CloudWatch logs

```powershell
aws logs tail "/ecs/textile-lab-backend" --since 30m --profile textile-lab --region ap-southeast-1
```

Replace the log group with the frontend or AI group if investigating those services. Review the output for sensitive data before sharing it.

### Generate Terraform dependency diagram

```powershell
cd C:\Users\dinin\devops-lab\textile-aws-infra
$env:Path += ";C:\Program Files\Graphviz\bin"
cmd.exe /c "terraform graph > terraform-dependencies.dot"
dot -Tsvg terraform-dependencies.dot -o terraform-dependencies.svg
Invoke-Item .\terraform-dependencies.svg
```

This is the Windows-compatible method that resolved the graph pipeline error. It assumes Graphviz is installed at the specified location and AWS authentication is valid for the Terraform S3 state backend. Terraform's dependency graph is not a full runtime architecture diagram.

### Git workflow for documentation

After saving the reviewed Markdown and exported architecture diagram in the AWS deployment repository:

```powershell
cd C:\Users\dinin\devops-lab\textile-automation-aws-deployment
git status --short
git add docs/textile-aws-devops-learning-roadmap.md
git --no-pager diff --cached
git commit -m "Document AWS DevOps learning roadmap and implementation"
git push origin main
```

Before committing, verify that only the intended non-sensitive document is staged. The existing workflows used application/workflow path filters, so documentation-only changes should not trigger those deployments if the workflow filters remain unchanged. Check the actual workflow configuration before relying on this behavior.

## 14. Official learning references

These are direct reference links for further study, not sources of independently verified project-specific facts. Product documentation and certification rules can change.

| Topic | Official resource |
| --- | --- |
| AWS architecture | [AWS Architecture Center](https://aws.amazon.com/architecture/) |
| Architecture icons | [AWS Architecture Icons](https://aws.amazon.com/architecture/icons/) |
| AWS Well-Architected | [AWS Well-Architected Framework](https://docs.aws.amazon.com/wellarchitected/latest/framework/welcome.html) |
| IAM | [IAM User Guide](https://docs.aws.amazon.com/IAM/latest/UserGuide/introduction.html) |
| VPC | [Amazon VPC User Guide](https://docs.aws.amazon.com/vpc/latest/userguide/what-is-amazon-vpc.html) |
| ECS | [Amazon ECS Developer Guide](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/Welcome.html) |
| ECR | [Amazon ECR User Guide](https://docs.aws.amazon.com/AmazonECR/latest/userguide/what-is-ecr.html) |
| RDS | [Amazon RDS User Guide](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/Welcome.html) |
| CloudWatch | [Amazon CloudWatch](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/WhatIsCloudWatch.html) |
| Terraform | [HashiCorp Terraform documentation](https://developer.hashicorp.com/terraform/docs) |
| Docker | [Docker documentation](https://docs.docker.com/) |
| GitHub Actions | [GitHub Actions documentation](https://docs.github.com/en/actions) |
| OIDC with AWS | [GitHub Actions OIDC in AWS](https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws) |
| Mermaid | [Mermaid documentation](https://mermaid.js.org/) |
| Diagram editor | [Draw.io](https://app.diagrams.net/) |
| AWS Free Tier | [AWS Free Tier](https://aws.amazon.com/free/) |
| AWS training | [AWS Skill Builder](https://skillbuilder.aws/) |
| Certification | [AWS Certification](https://aws.amazon.com/certification/) |

---

## Conclusion

The core AWS cloud deployment and three automated service release workflows were successfully completed. The learning journey covered application discovery, AWS identity, networking, Terraform, containerization, managed database integration, service discovery, load balancing, secure GitHub deployment authentication and real troubleshooting.

The immediate priority is to finish the portfolio documentation, not to provision unnecessary cloud services. After preserving the evidence, progress to automated testing, DevSecOps, deeper observability and local Kubernetes/GitOps exercises. Keep the commercial production application separate throughout.

**Evidence and limitations:** This record is based on the conversation's deployment screenshots, pasted configuration excerpts, previous learning summaries and retrieved earlier roadmap history. The complete repository, Terraform evidence ZIP, all live AWS resources, and individual contribution history were not independently audited for this document. Proposed practices are explicitly separated from completed work. This file includes a self-contained learning report, diagrams as code and reference commands; it does not include the actual application source, Terraform source, screenshots or deployment secrets.
