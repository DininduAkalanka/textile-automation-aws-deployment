# Troubleshooting Playbooks

| | |
| --- | --- |
| **Environment** | `textile-lab`, `ap-southeast-1` |
| **Last reviewed** | 2026-11-30 |

Playbooks guide **investigation** when the cause is not yet known. Once the cause is known, fix it with the matching [runbook](runbook.md) procedure.

---

## Principle: find the failing layer first

Work through the layers in order, and change nothing until the evidence points to a specific layer:

| # | Layer | Primary evidence |
| ---: | --- | --- |
| 1 | Identity | STS / IAM errors in workflow logs, ECS service events mentioning roles |
| 2 | Registry | Image pull errors in stopped-task reasons |
| 3 | Task startup | Stopped-task `stoppedReason`, container exit codes |
| 4 | Network | Timeouts, security group rules, route tables |
| 5 | Target health | ALB target health state and reason codes |
| 6 | Application | CloudWatch application logs |
| 7 | Pipeline verification | GitHub Actions logs, ECS deployment rollout state |

Redeploying everything at once hides the real cause.

```powershell
# Stopped-task reasons (most useful first step for startup failures)
$tasks = aws ecs list-tasks --cluster textile-lab-cluster --service-name textile-lab-backend --desired-status STOPPED --query "taskArns" --output text
aws ecs describe-tasks --cluster textile-lab-cluster --tasks $tasks `
  --query "tasks[].{Stopped:stoppedReason,Container:containers[0].reason,Exit:containers[0].exitCode}" --output table

# Recent service events
aws ecs describe-services --cluster textile-lab-cluster --services textile-lab-backend `
  --query "services[0].events[0:10].message" --output table
```

---

## PB-01 Service stuck at 0/1 running tasks

**Signals:** the service shows `Running 0 / Desired 1`, the target group has no registered targets, and tasks start and stop repeatedly.

| Likely cause | Check | Resolution |
| --- | --- | --- |
| ECS can't assume the task execution role | Service events or `stoppedReason` mention role assumption | Fix the execution role's trust policy (`ecs-tasks.amazonaws.com`) and permissions, then redeploy |
| Image can't be pulled | `CannotPullContainerError` | Confirm the image tag exists in ECR, the execution role has ECR read access, and the task has an egress path (public IP or endpoints) |
| Secret can't be read | `ResourceInitializationError` mentioning secrets | Check the secret ARN in the task definition and the execution role's `secretsmanager:GetSecretValue` permission |
| Application exits on start | Non-zero exit code. Check CloudWatch logs. | Fix configuration (environment, database URL) and redeploy |

**Past incident:** the frontend stayed at 0/1 because ECS could not assume its execution role. Correcting the role's trust, permissions and `iam:PassRole` access, then redeploying, fixed it.

## PB-02 Targets unhealthy or 502/503 from the ALB

| Likely cause | Check | Resolution |
| --- | --- | --- |
| Health check path or port wrong | Target health reason (`Target.ResponseCodeMismatch`, `Target.Timeout`) | Align the health check path, port and success codes with the application |
| Security group blocks ALB → task | Ingress rule for the container port from the ALB | Add or fix the specific ingress rule in Terraform |
| App slow to start | Targets flap to healthy after a delay | Increase the health check grace period on the service |
| No registered targets | Service has no running tasks | Go to PB-01 |

## PB-03 Pipeline fails at stability verification

**Signals:** the workflow times out while waiting for the service, but the service may become stable later.

1. Check the deployment state: `describe-services ... deployments[]`. Is the new revision `PRIMARY` and is `rolloutState` `IN_PROGRESS` or `FAILED`?
2. If tasks are healthy but slow, the time limit is too short. Use the bounded, revision-aware verification in the [CI/CD doc](../deployment/cicd-pipeline.md#6-deployment-verification).
3. If tasks keep failing, go to PB-01 or PB-02.

**Past incident:** the backend's first workflow exceeded the default waiter at 11 m 57 s. The service then stabilized. Replacing the waiter with revision-aware verification made later runs pass.

## PB-04 GitHub Actions can't assume the AWS role

**Signals:** `Not authorized to perform sts:AssumeRoleWithWebIdentity`.

| Check | Detail |
| --- | --- |
| Workflow permissions | `id-token: write` is present |
| Audience | `aud` condition is `sts.amazonaws.com` |
| Subject | The `sub` condition matches the repository, branch and **subject format** (repositories created after July 15, 2026 may use immutable-ID subjects) |
| Provider | The IAM OIDC provider exists for `token.actions.githubusercontent.com` |
| Role ARN | The workflow references the correct role ARN |

## PB-05 ECS update rejected: AZ rebalancing and `maximumPercent`

**Signal:** `AZ Rebalancing does not support maximumPercent <= 100`.
**Resolution:** use a deployment configuration that allows surge capacity, such as `minimumHealthyPercent=100`, `maximumPercent=200`.

## PB-06 Terraform plan wants to revert task definitions

**Signal:** `terraform plan` shows task-definition or service image changes after CI/CD releases.
**Resolution:** this is expected drift under [ADR-0004](../architecture/decisions/0004-separate-infrastructure-and-release-ownership.md). Confirm that lifecycle settings exclude release-owned attributes. Don't apply a plan that would roll back the running image.

## PB-07 Backend can't reach the AI service or the database

| Check | Command / detail |
| --- | --- |
| Discovery records | `aws servicediscovery list-instances --service-id <ai-service-id>` shows current task IPs |
| Security group | Ingress for TCP 8000 (AI) and TCP 5432 (RDS) from the calling workload |
| API key | Backend and AI use the same secret version. Restart both after rotation. |
| Database state | `describe-db-instances` status is `available`, and the connection count is within limits |

## PB-08 Windows workstation issues

| Symptom | Cause | Resolution |
| --- | --- | --- |
| `terraform plan -out=...`: too many arguments | PowerShell argument parsing | `terraform plan "-out=lab.tfplan"` |
| Docker login to ECR fails when piped | PowerShell native pipeline handling | Run the login pipeline through `cmd.exe /c` |
| `terraform graph \| dot` syntax error near `digraph` | PowerShell pipeline encoding | `cmd.exe /c "terraform graph > graph.dot"`, then run `dot` separately |
| `dot` not recognized | Graphviz not on `PATH` | `$env:Path += ";C:\Program Files\Graphviz\bin"` |
| Terraform graph empty | Wrong working directory | Run from the Terraform root |
| Expired credentials | CLI session expired | Sign in to the profile again |
| AWS CLI `_awscrt` DLL blocked | Windows application control policy | Repair or update the AWS CLI with the official installer. Don't disable security controls. |
| `git push`: refspec `main` does not match | No initial commit | Commit first, then push |
| `git commit`: author identity unknown | Git identity not configured | `git config user.name` / `user.email` |

## PB-09 Unexplained Next.js "invalid server reference" log entries

**Observation:** sporadic entries with no confirmed source.
**Guidance:** usually caused by malformed or stale client requests. Track how often they occur. Don't treat them as an attack or an application-wide failure without corroborating evidence.
