# ADR-0007: Run database migrations as a manual, standalone ECS task

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-11 (recorded retrospectively on 2026-11-30) |
| **Deciders** | Dinindu Akalanka |

## Context

Prisma schema migrations must run against RDS from inside the VPC with database credentials from Secrets Manager. Running migrations automatically on every backend release risks applying schema changes before they are reviewed, and accidentally seeding demo data.

## Decision

We provide a dedicated migration task definition (`aws_ecs_task_definition.migration`) that runs Prisma migrations and exits. An operator runs it on demand with `aws ecs run-task`. Demo seeding is a separate step that must be explicitly enabled and is never run against a business database.

## Consequences

- Schema changes are deliberate and observable in CloudWatch logs.
- Releases that need a schema change need a manual, ordered step: migrate first, then deploy. This is documented in the [runbook](../../operations/runbook.md).
- A production version should add a gated migration stage with backward-compatibility checks and a tested recovery path.
