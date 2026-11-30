# Infrastructure as Code: Terraform

| | |
| --- | --- |
| **Scope** | All Terraform-managed AWS resources for the `textile-lab` environment |
| **Region** | `ap-southeast-1` |
| **State** | Amazon S3 remote backend |
| **Last reviewed** | 2026-11-30 |

---

## 1. Ownership model

| Layer | Owner | Examples |
| --- | --- | --- |
| Bootstrap (one-time, outside this configuration) | Operator, manually or with a separate bootstrap configuration | S3 state bucket, GitHub OIDC provider, IAM deployment and execution roles, Secrets Manager secrets |
| Infrastructure | **Terraform** (this configuration) | VPC, subnets, routing, security groups, ALB, ECS cluster and services, RDS, ECR, Cloud Map, log groups |
| Active application revision | **GitHub Actions** | Image tag and task-definition revision currently running |

See [ADR-0004](../architecture/decisions/0004-separate-infrastructure-and-release-ownership.md) for why releases are kept out of Terraform's control.

## 2. Managed resource inventory

From `terraform graph` on the live configuration:

![Terraform dependency graph](../architecture/terraform-dependencies.png)

| Domain | Resources |
| --- | --- |
| Network | `aws_vpc.lab`, `aws_subnet.lab` (6 subnets: public, app and db in two AZs), `aws_internet_gateway.lab`, `aws_route.public_internet`, `aws_route_table.public`, `aws_route_table.application`, `aws_route_table.database`, `aws_route_table_association.public`, `aws_route_table_association.application`, `aws_route_table_association.database` |
| Security groups | `aws_security_group.lab`, `aws_security_group.ecs_smoke` |
| Security group rules | Ingress: `alb_public`, `internal`, `database_from_ecs_smoke`. Egress: `internal`, `backend_https`, `ai_https`, `frontend_https`, `ecs_smoke_https`, `ecs_smoke_postgres` |
| Load balancing | `aws_lb.lab`, `aws_lb_listener.http`, `aws_lb_listener_rule.backend_public`, `aws_lb_listener_rule.backend_restricted`, `aws_lb_target_group.frontend`, `aws_lb_target_group.backend` |
| Containers | `aws_ecr_repository.lab` (3 repositories), `aws_ecs_cluster.lab`, `aws_ecs_service.frontend`, `aws_ecs_service.backend`, `aws_ecs_service.ai` |
| Task definitions | `aws_ecs_task_definition.frontend`, `.backend`, `.ai`, `.migration`, `.smoke` |
| Database | `aws_db_subnet_group.lab`, `aws_db_instance.lab` |
| Service discovery | `aws_service_discovery_private_dns_namespace.lab`, `aws_service_discovery_service.backend`, `aws_service_discovery_service.ai` |
| Logging | `aws_cloudwatch_log_group.frontend`, `.backend`, `.ai` |
| Data sources | `data.aws_caller_identity.current` (resolves the account ID when building role ARNs) |

## 3. Design conventions

- **Naming:** every resource uses the `textile-lab-` prefix, for example `textile-lab-alb` or `textile-lab-public-a`.
- **Tagging:** resources carry `Project=textile-aws-lab`, `Environment=lab` and `ManagedBy=Terraform`. Use these tags for cost allocation and cleanup audits.
- **Security group rules as separate resources:** each permitted flow is its own `aws_vpc_security_group_ingress_rule` / `aws_vpc_security_group_egress_rule`, so changes show up clearly in `terraform plan`.
- **Collections:** subnets and ECR repositories each come from a single resource block that iterates (`count` / `for_each`), which keeps per-AZ and per-service definitions consistent.
- **Account independence:** account-specific ARNs are derived from `data.aws_caller_identity.current` rather than hardcoded.
- **Smoke-test resources:** the `smoke` task definition and `ecs_smoke` security group exist so network and database connectivity can be checked on its own, before or apart from the application services.

## 4. Standard workflow

```powershell
cd <repo>\terraform
aws sts get-caller-identity --profile textile-lab     # confirm account and identity

terraform init
terraform fmt -check
terraform validate
terraform plan "-out=lab.tfplan"                      # quote the argument in PowerShell
# Review the plan: resources to add / change / destroy
terraform apply lab.tfplan
```

**Review checklist before `apply`**

- [ ] The account and region match the lab environment.
- [ ] No unexpected `destroy` or `replace` actions, especially for `aws_db_instance.lab`.
- [ ] Task-definition diffs are understood in light of [ADR-0004](../architecture/decisions/0004-separate-infrastructure-and-release-ownership.md).
- [ ] Security group changes don't widen exposure unintentionally.

## 5. State management

| Topic | Practice |
| --- | --- |
| Backend | S3 remote state, so state never lives only on one workstation |
| Locking | Confirm locking is enabled for the backend before multiple people or automation apply changes |
| Sensitive data | State and saved plans can contain secrets and resource identifiers. **Never commit them.** |
| Recovery | Enable versioning on the state bucket so earlier state versions can be restored |

Recommended `.gitignore` entries:

```gitignore
# Terraform
**/.terraform/*
*.tfstate
*.tfstate.*
*.tfplan
crash.log
crash.*.log
*.tfvars
!example.tfvars

# Local environment
.env
.env.*
```

> Commit `.terraform.lock.hcl` itself. It pins provider versions so every run uses the same ones.

## 6. Generating the dependency graph

```powershell
cd <repo>\terraform
$env:Path += ";C:\Program Files\Graphviz\bin"
cmd.exe /c "terraform graph > terraform-dependencies.dot"
dot -Tpng terraform-dependencies.dot -o ..\docs\architecture\terraform-dependencies.png
```

Use CMD redirection on Windows. Piping `terraform graph` through PowerShell can change the file encoding and break `dot`.

## 7. Known gaps and improvements

| Improvement | Benefit |
| --- | --- |
| Split into modules (`network`, `ecs-service`, `database`) | Reuse, clearer interfaces, smaller plans |
| Bring bootstrap resources (OIDC provider, IAM roles, secrets) under a separate Terraform configuration | Complete, reproducible environment rebuild |
| Add `terraform fmt`, `validate`, `tflint` and Checkov to a pull-request workflow | Catch errors and misconfigurations before apply |
| Post `terraform plan` output on pull requests | Reviewable infrastructure changes |
| Scheduled drift detection | Find console changes made outside Terraform |
| Variable validation blocks | Reject invalid inputs early |
