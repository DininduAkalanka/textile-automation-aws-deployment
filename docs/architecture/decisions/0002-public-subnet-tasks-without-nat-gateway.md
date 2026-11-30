# ADR-0002: Run ECS tasks in public subnets without a NAT Gateway

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-11 (recorded retrospectively on 2026-11-30) |
| **Deciders** | Dinindu Akalanka |

## Context

Fargate tasks need outbound HTTPS to Amazon ECR (image pulls), AWS Secrets Manager (startup secrets), Amazon CloudWatch Logs and the external Groq API. Options considered:

| Option | Assessment |
| --- | --- |
| Private subnets + NAT Gateway | Standard production pattern. Adds a fixed hourly charge per NAT Gateway plus data processing charges, and one per AZ for resilience. |
| Private subnets + VPC interface endpoints | No internet path for AWS APIs, but several hourly-billed endpoints, and still no route to the external Groq API |
| **Public subnets + task public IPs + restricted security groups** | Lowest fixed cost. Tasks reach AWS APIs and Groq through the Internet Gateway. |

## Decision

We run Fargate tasks in `textile-lab-public-a` / `textile-lab-public-b` with `assignPublicIp=ENABLED`, and rely on security group rules to restrict inbound traffic. The application subnets (`textile-lab-app-a` / `-b`) are provisioned but unused, so a later move to private tasks needs no subnet redesign.

## Consequences

- No NAT Gateway cost, which is one of the largest fixed costs in a small VPC.
- Each task holds a public IPv4 address, billed hourly. The security group rules are the main control against direct inbound access.
- This does not match the production pattern. A production version must move tasks to the application subnets with NAT or VPC endpoints ([Well-Architected review](../../well-architected-review.md)).
