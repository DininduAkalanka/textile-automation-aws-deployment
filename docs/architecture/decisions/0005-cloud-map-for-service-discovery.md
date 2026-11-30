# ADR-0005: Use AWS Cloud Map private DNS for service discovery

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-11 (recorded retrospectively on 2026-11-30) |
| **Deciders** | Dinindu Akalanka |

## Context

The frontend calls the backend, and the backend calls the AI service. Fargate tasks get new private IP addresses whenever they are replaced, so hardcoded addresses break on every deployment. Options considered: an internal ALB per service, ECS Service Connect, or Cloud Map DNS-based discovery.

## Decision

We create the private DNS namespace `textile-lab.internal` and register the `backend` and `ai` services with ECS service discovery. Clients use `backend.textile-lab.internal:3001` and `ai.textile-lab.internal:8000`.

## Consequences

- No extra load balancer cost for internal traffic. Names follow task replacement automatically.
- Cloud Map provides DNS resolution only. It does not proxy traffic, retry, or provide mTLS or traffic metrics. Service-to-service authentication is handled at the application layer (internal API key).
- DNS caching in clients can briefly point at replaced tasks during deployments.
