# CI/CD Pipeline

| | |
| --- | --- |
| **Platform** | GitHub Actions → Amazon ECR → Amazon ECS (Fargate) |
| **Authentication** | GitHub OIDC → AWS STS (no stored AWS keys) |
| **Workflows** | `deploy-frontend.yml`, `deploy-backend.yml`, `deploy-ai.yml` |
| **Last reviewed** | 2026-11-30 |

---

## 1. Overview

![Release pipeline](../architecture/diagrams/cicd-release-pipeline.png)

Each application service has its own workflow, so a change to one service never redeploys the others. All three follow the same release pattern.

| Workflow | Source path | ECR repository | ECS service |
| --- | --- | --- | --- |
| `deploy-frontend.yml` | `frontend/` | `textile-lab/frontend` | `textile-lab-frontend` |
| `deploy-backend.yml` | `backend/` | `textile-lab/backend` | `textile-lab-backend` |
| `deploy-ai.yml` | `ai/` | `textile-lab/ai` | `textile-lab-ai` |

**Triggers:** a push to `main` that changes the service's source path (or its workflow file), or a manual run (`workflow_dispatch`). Documentation-only changes don't trigger deployments, as long as the path filters exclude `docs/**` and `README.md`. Check the `paths:` block in each workflow before relying on this.

## 2. Stages

| # | Stage | What happens | Fails when |
| ---: | --- | --- | --- |
| 1 | Checkout | Source checked out at the triggering commit | — |
| 2 | Build | `docker build` for the service | Dockerfile or dependency errors |
| 3 | Tag | Image tagged `ci-<commit-sha>-<run-id>-<run-attempt>` | — |
| 4 | Authenticate | OIDC token exchanged for temporary credentials for `textile-lab-github-actions-role` | Trust policy mismatch (repository, branch or subject format) |
| 5 | Push | Docker logs in to ECR and pushes the image | Missing ECR permissions. The tag already exists (immutable repository). |
| 6 | Render | Current task definition read. The container image is replaced and read-only fields are removed. | Container name mismatch |
| 7 | Register | New task-definition revision registered | Missing `iam:PassRole` for the execution role, or an invalid definition |
| 8 | Deploy | ECS service updated to the new revision | Invalid deployment configuration |
| 9 | Verify | Polls `DescribeServices` until the **expected revision** is the primary deployment with running = desired, within a bounded time | Tasks fail to start, health checks fail, or the time limit is exceeded |

## 3. Authentication flow

![OIDC authentication flow](../architecture/diagrams/oidc-authentication-flow.png)

Workflow-level permissions needed:

```yaml
permissions:
  id-token: write   # request the OIDC JWT
  contents: read    # checkout
```

Reference trust-policy conditions for the deployment role (replace the placeholders, and match the subject format your repository uses):

```json
"Condition": {
  "StringEquals": {
    "token.actions.githubusercontent.com:aud": "sts.amazonaws.com",
    "token.actions.githubusercontent.com:sub": "repo:<owner>/<repo>:ref:refs/heads/main"
  }
}
```

> GitHub repositories created after July 15, 2026, or opted in to immutable subject claims, put immutable owner and repository IDs in the `sub` claim. If role assumption fails with `Not authorized to perform sts:AssumeRoleWithWebIdentity`, compare the token's `sub` with the trust policy first.

## 4. Deployment role permissions (reference)

This is a least-privilege reference for comparison with the live policy. It is not a copy of that policy.

| Service | Actions | Resource scope |
| --- | --- | --- |
| ECR | `ecr:GetAuthorizationToken` | `*` (this API doesn't support resource scoping) |
| ECR | `ecr:BatchCheckLayerAvailability`, `ecr:InitiateLayerUpload`, `ecr:UploadLayerPart`, `ecr:CompleteLayerUpload`, `ecr:PutImage`, `ecr:BatchGetImage` | The three `textile-lab/*` repositories |
| ECS | `ecs:DescribeTaskDefinition`, `ecs:RegisterTaskDefinition` | `*` (these actions don't support resource-level scoping) |
| ECS | `ecs:UpdateService`, `ecs:DescribeServices` | The three `textile-lab-*` services |
| IAM | `iam:PassRole` | Only the ECS task execution and task roles used by the task definitions, with condition `iam:PassedToService = ecs-tasks.amazonaws.com` |

## 5. Image versioning

- Repositories use **immutable tags** ([ADR-0006](../architecture/decisions/0006-immutable-image-tags.md)).
- The tag format `ci-<commit-sha>-<run-id>-<run-attempt>` is unique for every attempt, so re-running a workflow never collides with an existing tag.
- Every task-definition revision points to one exact image, which can be traced back to a commit and a workflow run.

## 6. Deployment verification

The default `aws ecs wait services-stable` waiter has a fixed timeout. The first backend workflow exceeded it, even though the service later became stable. The improved verification:

1. Records the task-definition revision registered in this run.
2. Polls the service until the **primary** deployment uses that revision and `runningCount == desiredCount`, with a configurable maximum wait.
3. On failure, prints recent ECS service events so the cause shows up in the workflow log.

## 7. Recorded runs

| Workflow | Trigger | Result | Duration |
| --- | --- | --- | --- |
| Frontend | Push to `main` | Success | 4 m 19 s |
| Frontend | Manual | Success | 4 m 5 s |
| Backend | Push (improved verification) | Success | 11 m 34 s |
| AI | Push to `main` | Success | 5 m 8 s |
| Backend | Initial version | Failed: stability wait timeout | 11 m 57 s |

These durations are from individual historical runs, not benchmarks.

## 8. Rollback

Rollback is currently manual. Redeploy the last known-good revision:

```powershell
aws ecs list-task-definitions --family-prefix <task-family> --sort DESC --max-items 5 `
  --profile textile-lab --region ap-southeast-1

aws ecs update-service --cluster textile-lab-cluster --service textile-lab-backend `
  --task-definition <task-family>:<previous-revision> `
  --profile textile-lab --region ap-southeast-1
```

See the [runbook](../operations/runbook.md#rb-04-roll-back-a-service).

## 9. Roadmap

| Improvement | Notes |
| --- | --- |
| **ECS deployment circuit breaker with rollback** | Fails a deployment that can't reach steady state and rolls back to the last completed deployment. Supported only with the rolling update (ECS) deployment controller. |
| Test gate | Unit and integration tests before the build stage |
| Security gates | Gitleaks (secrets), Trivy (image vulnerabilities), Checkov (IaC) |
| GitHub environments | Protection rules and required reviewers for deployments |
| Reusable workflow | One parameterized workflow called by the three service workflows |
| ECR lifecycle policy | Expire old CI images and keep recent releases |
| Migration stage | Gated, ordered schema migration before backend deployment |
