# ADR-0006: Use immutable ECR tags with unique per-run image versions

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-11 (recorded retrospectively on 2026-11-30) |
| **Deciders** | Dinindu Akalanka |

## Context

Mutable tags such as `latest` make it impossible to tell which code a running task contains, and an overwritten tag can change a deployment without a new task-definition revision.

## Decision

All three ECR repositories use **immutable tags**. The pipeline tags every image as `ci-<commit-sha>-<run-id>-<run-attempt>`, which is unique per workflow attempt, and references that exact tag in the new task-definition revision.

## Consequences

- Every running revision traces back to a commit and a workflow run.
- Rolling back means redeploying an earlier task-definition revision whose image still exists.
- Images build up over time. An ECR lifecycle policy should expire old untagged and CI images while keeping recent releases.
