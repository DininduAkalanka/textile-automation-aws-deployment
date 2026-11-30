# AWS Well-Architected Review

| | |
| --- | --- |
| **Workload** | `textile-lab`: Textile Automation Platform on AWS |
| **Review type** | Self-assessment against the six pillars of the AWS Well-Architected Framework |
| **Review date** | 2026-11-30 |
| **Workload intent** | Learning lab. This review identifies the gaps between the lab and a production-ready deployment. |

Risk ratings: **High**, meaning it should be addressed before any production use; **Medium**, meaning it should be addressed as the workload matures; **Low**, meaning it's an improvement opportunity.

---

## Summary

| Pillar | Strengths | Top risk | Rating |
| --- | --- | --- | --- |
| Operational excellence | IaC, per-service pipelines, documented runbooks and playbooks | No alarms. Runbooks untested in drills. | Medium |
| Security | OIDC deployments, Secrets Manager, segmented VPC, path-restricted ALB | HTTP-only public endpoint. Tasks with public IPs. | **High** |
| Reliability | Multi-AZ subnets and ALB, ECS self-healing, immutable releases | Single task per service, Single-AZ RDS, untested restore | **High** |
| Performance efficiency | Right-sized Fargate tasks, managed services | No load testing or auto scaling | Low |
| Cost optimization | No NAT Gateway, small instances, consistent tags | No budget alerts or log retention verified | Medium |
| Sustainability | Serverless containers, Graviton-based `t4g` database, scale-to-zero procedure | Always-on resources in an intermittent lab | Low |

---

## 1. Operational excellence

**In place**

- All core infrastructure is defined in Terraform with remote state. Operations are performed as code.
- Small, independent releases per service, each with a revision-aware verification step.
- [Runbooks](operations/runbook.md) for routine procedures and [playbooks](operations/troubleshooting.md) for investigation, kept with the code.
- Decisions recorded as [ADRs](architecture/decisions/README.md).

**Gaps and actions**

| Risk | Gap | Action |
| --- | --- | --- |
| Medium | No CloudWatch alarms or dashboards | Alarm on ECS running count < desired, ALB 5XX and unhealthy hosts, and RDS CPU and storage |
| Medium | Runbooks not exercised | Run a rollback and a restore drill, and record the results |
| Low | No deployment notifications | Notify on pipeline failure and on ECS deployment failure events |

## 2. Security

**In place**

- Strong identity foundation: GitHub OIDC with short-lived credentials, separate deployment and execution roles, and an operator identity with MFA.
- Security at several layers: subnet tiers, per-flow security group rules, ALB path restriction, and an internal API key between services.
- Secrets in Secrets Manager. RDS master credential managed in Secrets Manager.

**Gaps and actions**

| Risk | Gap | Action |
| --- | --- | --- |
| High | Public traffic over HTTP | ACM certificate, HTTPS listener, HTTP→HTTPS redirect |
| High | Tasks in public subnets with public IPs | Move tasks to the application subnets, with NAT or VPC endpoints |
| Medium | No automated security testing | Gitleaks, Trivy and Checkov in CI |
| Medium | No secret rotation | Rotation for database credentials and the internal API key |
| Medium | Limited detection | CloudTrail trail, GuardDuty, alerting |
| Medium | Encryption at rest not verified | Confirm RDS storage encryption. Enforce it for any rebuild. |

## 3. Reliability

**In place**

- ALB and subnets in two Availability Zones. ECS replaces failed tasks automatically.
- Health-checked routing through target groups.
- Immutable images allow deterministic rollback to an earlier revision.
- Infrastructure can be rebuilt from Terraform.

**Gaps and actions**

| Risk | Gap | Action |
| --- | --- | --- |
| High | One task per service | Two or more tasks per service spread across AZs |
| High | Backup restore not tested | Restore a snapshot to a new instance and verify the application against it |
| Medium | Single-AZ RDS | Multi-AZ where the availability target justifies the cost |
| Medium | Manual rollback | ECS deployment circuit breaker with automatic rollback |
| Medium | Manual migrations | Gated migration stage with backward-compatible schema changes |

## 4. Performance efficiency

**In place:** managed services (Fargate, RDS, ALB) and measured low utilization (backend under 1% CPU, about 6% memory over 3 hours).

| Risk | Gap | Action |
| --- | --- | --- |
| Low | No load or performance testing | Baseline with a load-testing tool against a non-production copy |
| Low | No service auto scaling | Target-tracking scaling on CPU or ALB request count |
| Low | No CDN for static assets | Consider CloudFront in front of the ALB |

## 5. Cost optimization

**In place:** no NAT Gateway, small task and instance sizes, DNS-based discovery instead of internal load balancers, consistent cost tags, and a documented [scale-to-zero procedure](operations/runbook.md#rb-08-pause-the-environment-to-reduce-cost). See [Cost management](cost/cost-management.md).

| Risk | Gap | Action |
| --- | --- | --- |
| Medium | No budget alerts | AWS Budgets with threshold notifications |
| Medium | Log retention unverified | Set retention on all log groups |
| Low | ECR images build up | Lifecycle policy |
| Low | Public IPv4 charges | Private tasks with endpoints, or fewer public addresses |

## 6. Sustainability

**In place:** serverless containers sized to demand, a Graviton-based `db.t4g.micro` instance, and the ability to pause the environment when idle.

| Risk | Gap | Action |
| --- | --- | --- |
| Low | Resources run continuously in an intermittently used lab | Scheduled scale-down outside study hours |
| Low | x86 container images | Evaluate ARM64 (Graviton) Fargate tasks |

---

## Improvement plan

| Priority | Item | Pillars |
| ---: | --- | --- |
| 1 | HTTPS with ACM and a custom domain | Security |
| 2 | CloudWatch alarms and AWS Budgets | Operational excellence, cost |
| 3 | Snapshot restore drill | Reliability |
| 4 | Security scanning and test gates in CI | Security, operational excellence |
| 5 | ECS deployment circuit breaker | Reliability |
| 6 | Private application subnets | Security |
| 7 | Two tasks per service and auto scaling | Reliability, performance |
| 8 | Terraform modules and plan-on-pull-request | Operational excellence |
