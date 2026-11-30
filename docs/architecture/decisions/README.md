# Architecture Decision Records

This directory records the significant architectural decisions for the `textile-lab` AWS environment. It follows the ADR process described in AWS Prescriptive Guidance: each record captures the **context** (including the options considered), the **decision**, and its **consequences**.

## Index

| ADR | Title | Status |
| --- | --- | --- |
| [ADR-0001](0001-ecs-fargate-for-container-compute.md) | Use Amazon ECS on AWS Fargate for container compute | Accepted |
| [ADR-0002](0002-public-subnet-tasks-without-nat-gateway.md) | Run ECS tasks in public subnets without a NAT Gateway | Accepted |
| [ADR-0003](0003-github-oidc-for-deployment-credentials.md) | Authenticate GitHub Actions to AWS with OIDC | Accepted |
| [ADR-0004](0004-separate-infrastructure-and-release-ownership.md) | Separate infrastructure ownership (Terraform) from release ownership (CI/CD) | Accepted |
| [ADR-0005](0005-cloud-map-for-service-discovery.md) | Use AWS Cloud Map private DNS for service discovery | Accepted |
| [ADR-0006](0006-immutable-image-tags.md) | Use immutable ECR tags with unique per-run image versions | Accepted |
| [ADR-0007](0007-manual-database-migration-task.md) | Run database migrations as a manual, standalone ECS task | Accepted |

## Process

1. Copy the template below into a new file named `NNNN-short-title.md`, using the next number.
2. Set the status to **Proposed** and describe the context, the options considered, the decision and its trade-offs.
3. Once the decision is accepted, set the status to **Accepted**. Accepted ADRs are not edited. If a decision changes, write a new ADR that **supersedes** the old one, and update the old record's status to `Superseded by ADR-NNNN`.

> The records in this directory were written retrospectively, after implementation, to capture the reasoning behind the lab's design.

## Template

```markdown
# ADR-NNNN: <Decision title>

| | |
| --- | --- |
| **Status** | Proposed / Accepted / Superseded by ADR-NNNN |
| **Date** | YYYY-MM-DD |
| **Deciders** | <names> |

## Context
<The problem, forces and constraints. List the options considered and assess each.>

## Decision
<State the decision directly: "We use ...".>

## Consequences
<Positive and negative outcomes, trade-offs and follow-up work.>
```
