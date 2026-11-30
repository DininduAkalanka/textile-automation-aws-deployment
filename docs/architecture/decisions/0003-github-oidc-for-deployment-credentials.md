# ADR-0003: Authenticate GitHub Actions to AWS with OIDC

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-11 (recorded retrospectively on 2026-11-30) |
| **Deciders** | Dinindu Akalanka |

## Context

The release workflows must push images to ECR and update ECS services. Options considered:

| Option | Assessment |
| --- | --- |
| IAM user access keys stored as GitHub secrets | Long-lived credentials. Rotation burden and high impact if leaked. |
| **GitHub OIDC identity provider + `sts:AssumeRoleWithWebIdentity`** | Short-lived, automatically expiring credentials. Trust is scoped to the repository and branch. |

## Decision

We register `token.actions.githubusercontent.com` as an IAM OpenID Connect provider and create `textile-lab-github-actions-role`. Its trust policy checks the token audience (`sts.amazonaws.com`) and subject (repository and branch). Workflows request an ID token (`permissions: id-token: write`) and assume the role for each run.

## Consequences

- No AWS access keys are stored in GitHub.
- The deployment role is separate from the ECS task execution roles. The pipeline needs `iam:PassRole` only for the execution roles referenced by its task definitions.
- The trust policy must match GitHub's subject claim format. Repositories created after July 15, 2026, or opted in to immutable subject claims, use a `sub` that contains immutable owner and repository IDs, so trust policies need to be written for the correct format.
- The role's permission policy must be reviewed for least privilege before it is reused elsewhere.
