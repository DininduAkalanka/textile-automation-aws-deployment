# Security Overview

| | |
| --- | --- |
| **Scope** | `textile-lab` AWS environment and its release pipeline |
| **Classification** | Learning lab. Not approved for real customer data or payments. |
| **Last reviewed** | 2026-11-30 |

---

## 1. Security posture summary

| Area | Implemented control | Residual risk / gap |
| --- | --- | --- |
| CI/CD identity | GitHub OIDC with short-lived STS credentials. Trust scoped to repository and branch. | Permission policy not independently audited for least privilege |
| Runtime identity | Dedicated ECS task execution roles for image pulls, secrets and logs | Role permissions should be reviewed periodically |
| Secrets | Secrets Manager injection at task start. RDS master password managed in Secrets Manager. | No rotation schedule for application secrets |
| Network | Three-tier VPC. RDS in private DB subnets. Per-flow security group rules. | Tasks have public IPs. No WAF. |
| Edge | Single public entry point (ALB). Backend exposed only for permitted paths. | **HTTP only**, so traffic is unencrypted in transit |
| Service-to-service | Internal API key between backend and AI service | No mTLS. Key rotation is manual. |
| Supply chain | Immutable ECR tags, traceable to commit and run | No image or dependency scanning yet |
| Detection | CloudWatch application logs, ECS events | No alarms, CloudTrail review or GuardDuty yet |
| Data | Managed PostgreSQL. Lab and demo data only. | Encryption-at-rest settings and backup restore not verified |

## 2. Identity and access management

### 2.1 Principals

| Principal | Used by | Purpose |
| --- | --- | --- |
| Operator IAM identity (MFA enabled) | Engineer workstation (`textile-lab` CLI profile) | Terraform, operations, investigation |
| `textile-lab-github-actions-role` | GitHub Actions through OIDC | Push images, register task definitions, update services |
| ECS task execution roles | Amazon ECS agent | Pull images from ECR, read startup secrets, write CloudWatch logs |

### 2.2 Keyless deployment

![OIDC authentication flow](../architecture/diagrams/oidc-authentication-flow.png)

- No AWS access keys are stored in GitHub. Every run gets credentials that expire automatically.
- The trust policy checks the `aud` (`sts.amazonaws.com`) and `sub` claims of the GitHub token. Evaluating the `sub` condition key is the AWS-recommended control for any role that trusts GitHub's OIDC provider.
- `iam:PassRole` is limited to the execution roles referenced by the task definitions.

### 2.3 Principles applied

- Separate roles for separate duties: deploying is not the same as running.
- Temporary credentials everywhere: OIDC for CI, and a CLI login session for operators.
- Day-to-day operations use an IAM operator identity with MFA, not the root user.

## 3. Network security

![Network topology](../architecture/diagrams/network-topology.png)

| Control | Implementation |
| --- | --- |
| Segmentation | Public, application and database subnet tiers across two AZs |
| Database isolation | The database route table has no internet route. Port 5432 is allowed only from the application, migration and smoke-test workloads. |
| Ingress | ALB on HTTP 80 is the only public listener. Task ports (3000, 3001, 8000) are not intended for direct internet access. |
| Egress | Explicit HTTPS egress rules per workload (`frontend_https`, `backend_https`, `ai_https`) for AWS APIs and the Groq API |
| Path restriction | The `backend_public` listener rule forwards permitted API paths. The `backend_restricted` rule keeps sensitive routes off the public listener. |

## 4. Secrets management

| Secret type | Storage | Delivery |
| --- | --- | --- |
| Database connection credentials | AWS Secrets Manager | Injected into the backend, AI and migration tasks at startup through task-definition secret references |
| RDS master credential | Secrets Manager (RDS-managed secret) | Administrative use only |
| JWT signing secret | Secrets Manager | Backend task startup |
| Internal AI API key | Secrets Manager | Backend and AI task startup |

Exact secret names and the mapping from secrets to containers are defined in the task definitions.

**Rules**

- Secret values never appear in Git, Terraform variables committed to the repository, workflow files, diagrams or screenshots.
- AWS console screenshots are **not published** because they expose account IDs, ARNs, endpoints and secret identifiers.
- Terraform state and saved plans are treated as sensitive and are never committed.

## 5. Data protection

| Topic | Status |
| --- | --- |
| In transit, public | **Not encrypted (HTTP).** Do not enter real passwords, payment details or personal data. |
| In transit, internal | HTTP inside the VPC between services. TLS to the Groq API and AWS endpoints. |
| At rest | RDS storage encryption setting not verified for this document |
| Backups | Snapshots exist. A restore has **not** been tested. |
| Data classification | Demo and seed data only. No production customer data. |

## 6. Software supply chain

- Container images are built from source in GitHub Actions for every release.
- Immutable ECR tags stop a deployed tag from being overwritten.
- **Planned:** Gitleaks (secret scanning), Trivy (image and dependency scanning), Checkov (Terraform misconfiguration scanning), Dependabot for dependency updates.

## 7. Logging and detection

| Source | Status |
| --- | --- |
| Application logs | CloudWatch log groups per service |
| ECS service events | Available through the console and the `DescribeServices` API |
| AWS API audit | CloudTrail event history available by default. No trail or alerting configured. |
| Threat detection | Not enabled (GuardDuty recommended for production) |

## 8. Hardening backlog

| Priority | Item |
| --- | --- |
| High | HTTPS with an ACM certificate, a custom domain, and an HTTP→HTTPS redirect |
| High | Move tasks to private application subnets (NAT Gateway or VPC endpoints) |
| High | Least-privilege review of the deployment and execution role policies |
| Medium | Secret rotation for database credentials and the internal API key |
| Medium | Image, dependency and IaC scanning gates in CI |
| Medium | AWS WAF on the ALB |
| Medium | Verify RDS encryption at rest and test a snapshot restore |
| Low | CloudTrail trail with log file validation, GuardDuty, Security Hub |

## 9. Reporting a vulnerability

See [`SECURITY.md`](../../SECURITY.md).
