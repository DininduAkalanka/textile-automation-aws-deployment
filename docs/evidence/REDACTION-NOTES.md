# AWS Deployment Evidence: Redaction Notes

Screenshots captured on 30 November 2026 from the `textile-lab` AWS environment (ap-southeast-1).
All identifying values are covered with **solid boxes**, not blur. Blur can sometimes be reversed on text, and solid boxes cannot.

No passwords, access keys or secret values appeared in any screenshot. What was hidden are **identifiers**
that should not be published.

| File | Shows | Hidden |
| --- | --- | --- |
| 01-ecs-cluster-overview.png | Cluster with 3 services, 3 running tasks, 0 pending | Browser status-bar URL |
| 02-ecs-services-running.png | All 3 services Active, 1/1 tasks, deployments Completed | Service ARNs |
| 03-ecs-backend-health-metrics.png | Backend target health and CPU/memory utilization | Nothing sensitive present |
| 04-rds-database-available.png | RDS PostgreSQL db.t4g.micro, Available | Nothing sensitive present |
| 05-alb-details-and-listener.png | Internet-facing ALB, 2 AZs, HTTP:80 listener, 3 rules | Load balancer ARN, DNS name, VPC ID, subnet IDs, hosted zone ID, console username |
| 06-alb-backend-target-group.png | Backend target group, 1 healthy IP target on :3001 | Target group ARN, VPC ID, target IP, console username |
| 07-alb-frontend-target-group.png | Frontend target group, 1 healthy IP target on :3000 | Target group ARN, VPC ID, target IP, console username |
| 08-vpc-resource-map.png | VPC with 6 subnets, 4 route tables, Internet Gateway | VPC ID, owner (account) ID, VPC ARN, main route table ID, console username |
| 09-cloud-map-namespace-services.png | textile-lab.internal namespace, backend and ai services, tags | Namespace ARN, service IDs and ARNs, account IDs, console username and account ID |
| 10-iam-github-oidc-provider.png | GitHub OIDC identity provider configured | Console username |
| 11-rds-dashboard.png | RDS overview: 1 instance, 2 snapshots | Console username, browser status-bar URL |
| 12-rds-connectivity-security.png | DB summary, IAM auth and internet gateway disabled, Secrets Manager-managed credentials | Secrets Manager secret ARN, database endpoint, certificate download URL, console username |
| 13-terraform-dependency-graph.png | Terraform resource dependency graph | Nothing sensitive present |

## Usage tips
- LinkedIn and portfolio: lead with 13 (Terraform), 02 (ECS services), 08 (VPC map) and 06 or 07 (healthy targets).
- Keep the original, unredacted screenshots private. Never upload them anywhere.
