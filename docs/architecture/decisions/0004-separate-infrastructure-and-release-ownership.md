# ADR-0004: Separate infrastructure ownership (Terraform) from release ownership (CI/CD)

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-11 (recorded retrospectively on 2026-11-30) |
| **Deciders** | Dinindu Akalanka |

## Context

Terraform creates the ECS services and their initial task definitions. The release pipeline then registers new task-definition revisions with new image tags. If both tools manage the active revision, `terraform apply` rolls the service back to the image recorded in Terraform, undoing a release.

## Decision

**Terraform owns infrastructure**: network, load balancer, cluster, services, log groups, the database and service discovery. **The release pipeline owns the active application revision**: image tag and task-definition revision. Terraform lifecycle settings are configured so infrastructure applies do not revert revisions deployed by the pipeline.

## Consequences

- Infrastructure changes and application releases can happen independently without fighting each other.
- Task-definition changes that are not image changes (CPU and memory, environment variables, secrets references) must be coordinated deliberately, because Terraform no longer silently enforces the running revision.
- Drift between Terraform's recorded task definition and the live revision is expected and must be understood when reading `terraform plan` output.
