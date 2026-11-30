# Teardown and Recovery

| | |
| --- | --- |
| **Status** | Plan prepared, **not executed** |
| **Environment** | `textile-lab`, `ap-southeast-1` |
| **Last reviewed** | 2026-11-30 |

> **Irreversible actions.** Deleting RDS, secrets or ECR images can permanently destroy data. Each step needs an explicit decision. Never run these steps against the commercial production environment.

---

## 1. Pre-teardown checklist

- [ ] Documentation, diagrams and this repository are up to date and pushed.
- [ ] Any required screenshots are stored **privately**, not in the public repository.
- [ ] Decide whether to keep a final RDS snapshot or a `pg_dump` export.
- [ ] Decide whether to keep any container images (for example, the last release of each service).
- [ ] The deployment workflows are disabled, so no push can deploy into a half-removed environment (**GitHub → Actions → workflow → Disable workflow**).

## 2. Teardown sequence

| Step | Action | Notes |
| ---: | --- | --- |
| 1 | Confirm identity and region | `aws sts get-caller-identity`, region `ap-southeast-1` |
| 2 | `terraform plan -destroy "-out=destroy.tfplan"` | Review every resource listed |
| 3 | Check RDS protections | Deletion protection and the final-snapshot setting decide whether destroy succeeds and what's kept |
| 4 | Empty the ECR repositories if required | Non-empty repositories can block deletion unless force-delete is configured |
| 5 | `terraform apply destroy.tfplan` | Only after explicit approval |
| 6 | Remove the bootstrap resources outside Terraform | GitHub OIDC provider, deployment role and policies, execution roles, Secrets Manager secrets (mind their recovery window), leftover snapshots and log groups |
| 7 | Decide what to do with the state bucket | Keep it if a rebuild is planned. Otherwise empty it, including all versions, and delete it. |
| 8 | Verify | Resource Groups and Tag Editor search for `Project=textile-aws-lab`, plus the VPC, ECS, RDS, ECR, ELB and Secrets Manager consoles |
| 9 | Check billing | Billing and Cost Management a few days later, to confirm charges have stopped |

## 3. Rebuild sequence

| Order | Step | Reference |
| ---: | --- | --- |
| 1 | Bootstrap: state bucket, OIDC provider, IAM roles, secrets | [Terraform: ownership model](../infrastructure/terraform.md#1-ownership-model) |
| 2 | `terraform init` / `plan` / `apply` | [Terraform: standard workflow](../infrastructure/terraform.md#4-standard-workflow) |
| 3 | Build and push the initial images (or run each workflow manually) | [CI/CD pipeline](../deployment/cicd-pipeline.md) |
| 4 | Run database migrations (and seed demo data if required) | [RB-06](runbook.md#rb-06-run-database-migrations) |
| 5 | Deploy all three services and verify health | [RB-01](runbook.md#rb-01-check-environment-health) |
| 6 | Re-enable the deployment workflows | GitHub → Actions |

## 4. Recovery scenarios

| Scenario | Recovery path | Tested |
| --- | --- | --- |
| Bad application release | Roll back to the previous task-definition revision ([RB-04](runbook.md#rb-04-roll-back-a-service)) | Procedure documented |
| Task or AZ failure | ECS replaces the task automatically. A brief outage is expected with one task. | Behavior inherent to ECS |
| Database corruption or bad migration | Restore an RDS snapshot to a new instance and repoint the application secrets | **Not tested** |
| Accidental infrastructure deletion | Re-apply Terraform from the S3 state and source | **Not tested** |
| Full environment loss | Run the rebuild sequence above | **Not tested** |

Running a snapshot-restore drill is a top recommended next step ([Well-Architected review](../well-architected-review.md)).
