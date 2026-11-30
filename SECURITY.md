# Security Policy

## Scope

This repository contains a **learning-lab** deployment of the Textile Automation Platform on AWS. It is not the commercial production system, and the lab environment does not process real customer or payment data.

## Reporting a vulnerability

If you find a security issue in this repository, such as an exposed secret, an insecure workflow or an infrastructure misconfiguration:

1. **Do not open a public issue.**
2. Report it privately through GitHub's **Security → Report a vulnerability** (private vulnerability reporting) on this repository, or contact the maintainer directly through their GitHub profile.
3. Include the affected file or resource, steps to reproduce, and the potential impact.

You can expect an acknowledgement within a few days.

## Handling of sensitive data in this repository

- No AWS access keys are used by CI/CD. Deployments authenticate with GitHub OIDC.
- Terraform state, saved plans, `.env` files and AWS console screenshots are never committed.
- Secret values live only in AWS Secrets Manager.

See [`docs/security/security-overview.md`](docs/security/security-overview.md) for the full security design.
