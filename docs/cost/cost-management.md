# Cost Management

| | |
| --- | --- |
| **Account plan (snapshot)** | AWS Free Plan with promotional credits |
| **Region** | `ap-southeast-1` |
| **Last reviewed** | 2026-11-30 |

> Check current prices with the AWS Pricing Calculator and current spend in Billing and Cost Management. The figures here describe design choices and cost drivers. They are not a bill.

---

## 1. Cost-conscious design decisions

| Decision | Effect |
| --- | --- |
| No NAT Gateway ([ADR-0002](../architecture/decisions/0002-public-subnet-tasks-without-nat-gateway.md)) | Avoids the hourly NAT Gateway charge and per-GB processing charge |
| One Fargate task per service, small CPU and memory | Minimal compute hours. Measured backend utilization is low (under 1% CPU, about 6% memory, 3-hour window). |
| `db.t4g.micro` Single-AZ RDS | Smallest practical managed PostgreSQL footprint. No standby instance cost. |
| Cloud Map DNS instead of internal load balancers | No extra load balancer charges for service-to-service traffic |
| Three ECR repositories with immutable tags | Storage only. Add lifecycle rules to cap growth. |

## 2. Cost drivers while running

| Resource | Billing dimension | Notes |
| --- | --- | --- |
| Application Load Balancer | Hourly plus capacity units | Bills even when ECS services are scaled to zero |
| Amazon RDS | Instance hours, storage, backup storage beyond the free allocation, snapshots | Stopping the instance pauses instance hours but not storage |
| AWS Fargate | vCPU-hours and GB-hours per running task | Scales with task size and count |
| Public IPv4 addresses | Per address per hour. AWS charges $0.005 per public IPv4 address per hour, whether attached to a service or not. | About 5 addresses here: one per running task plus the ALB's addresses (typically one per AZ). That's roughly 5 × $0.005 × 730 h ≈ **$18 per month**. The EC2 free-tier IPv4 allowance applies to EC2 instances, so don't assume it covers Fargate or ALB addresses. |
| Secrets Manager | Per secret per month plus API calls | Small, fixed |
| CloudWatch Logs | Ingestion plus storage | Set a retention period on every log group |
| Amazon ECR | Storage | Grows with every release unless lifecycle rules apply |
| S3 (Terraform state) | Storage and requests | Negligible |

## 3. Credit snapshot (historical)

| Item | Value at time of capture |
| --- | --- |
| Account plan | FREE |
| Issued credits | USD 140.00 |
| Remaining credits | About USD 139.73 |
| Recorded plan expiration | 23 February 2027 |

Credit expiry and plan expiry can differ. Don't assume remaining credits allow continued use after the plan expires.

## 4. Guardrails

| Guardrail | Status | Action |
| --- | --- | --- |
| AWS Budgets alert | Recommended | Create a monthly cost budget with email alerts at 50%, 80% and 100% |
| Cost allocation tags | Tags applied | Activate `Project` and `Environment` as cost allocation tags in Billing |
| CloudWatch log retention | To verify | Set retention (for example 14–30 days) on `/ecs/textile-lab-*` |
| ECR lifecycle policy | Recommended | Expire untagged images and keep the most recent N CI images per repository |
| Snapshot hygiene | Recommended | Delete manual snapshots that are no longer needed |

## 5. Reducing spend

| Scenario | Procedure |
| --- | --- |
| Idle for hours or days | Scale services to 0 and stop RDS ([RB-08](../operations/runbook.md#rb-08-pause-the-environment-to-reduce-cost)). The ALB and storage still bill. |
| Idle for weeks or longer | Decommission with [teardown and recovery](../operations/teardown-and-recovery.md) after preserving the evidence |
| Right-size | Review CloudWatch CPU and memory, and lower task CPU and memory where utilization stays low |
