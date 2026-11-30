# Documentation

Technical documentation for the `textile-lab` AWS deployment of the Textile Automation Platform. Its structure follows AWS Well-Architected practice: architecture and decisions first, then build and release, security, operations and cost.

## Documentation map

| Area | Document | What it covers |
| --- | --- | --- |
| Architecture | [Architecture overview](architecture/architecture-overview.md) | System context, components, network, traffic matrix, runtime flows, quality attributes |
| | [Architecture Decision Records](architecture/decisions/README.md) | Seven ADRs with context, options, decision and consequences |
| | [Well-Architected review](well-architected-review.md) | Six-pillar self-assessment, risks and prioritized improvement plan |
| Build and release | [Infrastructure as Code (Terraform)](infrastructure/terraform.md) | Resource inventory, conventions, workflow, state management |
| | [CI/CD pipeline](deployment/cicd-pipeline.md) | Workflows, stages, OIDC, permissions, versioning, verification, rollback |
| Security | [Security overview](security/security-overview.md) | IAM, network, secrets, data protection, supply chain, hardening backlog |
| Operations | [Runbook](operations/runbook.md) | Routine procedures: health checks, deploy, rollback, migrations, scaling, pause |
| | [Troubleshooting playbooks](operations/troubleshooting.md) | Layered investigation guides and past incidents |
| | [Teardown and recovery](operations/teardown-and-recovery.md) | Decommissioning, rebuild order, recovery scenarios |
| Cost | [Cost management](cost/cost-management.md) | Cost drivers, design decisions, guardrails |
| History | [Learning roadmap and implementation record](textile-aws-devops-learning-roadmap.md) | Full phase-by-phase implementation journal |

## Diagrams

| Diagram | File | Source |
| --- | --- | --- |
| AWS cloud architecture and CI/CD | [`architecture/aws-cloud-architecture.png`](architecture/aws-cloud-architecture.png) | Eraser |
| Network topology | [`architecture/diagrams/network-topology.png`](architecture/diagrams/network-topology.png) | [`.svg`](architecture/diagrams/network-topology.svg) |
| Release pipeline | [`architecture/diagrams/cicd-release-pipeline.png`](architecture/diagrams/cicd-release-pipeline.png) | [`.svg`](architecture/diagrams/cicd-release-pipeline.svg) |
| OIDC authentication flow | [`architecture/diagrams/oidc-authentication-flow.png`](architecture/diagrams/oidc-authentication-flow.png) | [`.svg`](architecture/diagrams/oidc-authentication-flow.svg) |
| Terraform dependency graph | [`architecture/terraform-dependencies.png`](architecture/terraform-dependencies.png) | `terraform graph` + Graphviz |

## Documentation standards

- **Accuracy over completeness:** documents describe what was built and observed. Anything not verified is labeled as such, and recommendations are kept separate from implemented controls.
- **No sensitive identifiers:** account IDs, ARNs, endpoints, IP addresses and secret values are never included. AWS console screenshots are kept private.
- **Review metadata:** every document carries a last-reviewed date. Update it whenever the document changes.
- **Decisions are immutable:** a changed decision gets a new ADR that supersedes the old one.
