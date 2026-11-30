# ADR-0001: Use Amazon ECS on AWS Fargate for container compute

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-11 (recorded retrospectively on 2026-11-30) |
| **Deciders** | Dinindu Akalanka |

## Context

Three containerized services (Next.js, NestJS, FastAPI) need a managed runtime with load-balancer integration, private service discovery and per-service deployments. Options considered:

| Option | Assessment |
| --- | --- |
| Amazon EC2 with Docker | Full control, but needs OS patching, capacity management and custom deployment tooling |
| Amazon ECS on EC2 | Managed scheduling, but still needs worker instances to be sized, patched and scaled |
| **Amazon ECS on AWS Fargate** | Serverless task capacity. Native ALB, Cloud Map, Secrets Manager and CloudWatch integration |
| Amazon EKS | Powerful, but brings control-plane cost and Kubernetes operational overhead out of proportion for three services |

## Decision

We use **Amazon ECS with the Fargate launch type**. Each application is an ECS service with its own task definition, target group (where public) and CloudWatch log group, all in the `textile-lab-cluster` cluster.

## Consequences

- No servers to patch or scale. Compute is sized per task.
- Each service deploys and scales on its own.
- Per-vCPU and per-GB costs are higher than well-utilized EC2 capacity. That is acceptable at lab scale.
- Kubernetes skills and tooling (Helm, Argo CD) are not exercised. They are tracked as a separate learning track.
