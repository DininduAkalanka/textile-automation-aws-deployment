# Operations Runbook

| | |
| --- | --- |
| **Environment** | `textile-lab`, `ap-southeast-1` |
| **Audience** | Operator with the `textile-lab` AWS CLI profile |
| **Last reviewed** | 2026-11-30 |

Runbooks are step-by-step procedures for **known, routine** tasks. For investigating unexpected behavior, use the [troubleshooting playbooks](troubleshooting.md).

---

## Before you start

```powershell
aws login --profile textile-lab            # or your configured sign-in method
$env:AWS_PROFILE = "textile-lab"
$env:AWS_REGION  = "ap-southeast-1"
aws sts get-caller-identity                 # confirm you are in the lab account
```

> Every command below assumes `AWS_PROFILE` and `AWS_REGION` are set. Never run these against a production account.

## Quick reference

| Resource | Name |
| --- | --- |
| Cluster | `textile-lab-cluster` |
| Services | `textile-lab-frontend`, `textile-lab-backend`, `textile-lab-ai` |
| Target groups | `textile-lab-frontend-tg`, `textile-lab-backend-tg` |
| Log groups | `/ecs/textile-lab-frontend`, `/ecs/textile-lab-backend`, `/ecs/textile-lab-ai` |
| Database | `textile-lab-postgres` |
| Load balancer | `textile-lab-alb` |

---

## RB-01 Check environment health

```powershell
# 1. ECS services: desired vs running vs pending
aws ecs describe-services --cluster textile-lab-cluster `
  --services textile-lab-frontend textile-lab-backend textile-lab-ai `
  --query "services[].{Service:serviceName,Status:status,Desired:desiredCount,Running:runningCount,Pending:pendingCount,Rollout:deployments[0].rolloutState}" `
  --output table

# 2. ALB target health
foreach ($tg in "textile-lab-frontend-tg","textile-lab-backend-tg") {
  $arn = aws elbv2 describe-target-groups --names $tg --query "TargetGroups[0].TargetGroupArn" --output text
  aws elbv2 describe-target-health --target-group-arn $arn `
    --query "TargetHealthDescriptions[].{Target:Target.Id,Port:Target.Port,State:TargetHealth.State}" --output table
}

# 3. Database status
aws rds describe-db-instances --db-instance-identifier textile-lab-postgres `
  --query "DBInstances[0].{Status:DBInstanceStatus,Class:DBInstanceClass,MultiAZ:MultiAZ}" --output table
```

**Healthy state:** every service shows `Running = Desired = 1`, `Pending = 0` and rollout `COMPLETED`. All targets are `healthy`. The database is `available`.

## RB-02 View application logs

```powershell
aws logs tail "/ecs/textile-lab-backend" --since 30m --follow
aws logs tail "/ecs/textile-lab-ai" --since 1h --filter-pattern "ERROR"
```

Review log output before sharing it. It may contain request data.

## RB-03 Deploy a service

**Preferred:** push a change to the service's path on `main`, or run the service's workflow manually from **GitHub → Actions → deploy-<service> → Run workflow**.

**Verify:** run RB-01 and confirm the service's primary deployment uses the new task-definition revision:

```powershell
aws ecs describe-services --cluster textile-lab-cluster --services textile-lab-backend `
  --query "services[0].deployments[].{Status:status,TaskDef:taskDefinition,Rollout:rolloutState,Running:runningCount}" --output table
```

## RB-04 Roll back a service

1. Find the previous revision:
   ```powershell
   aws ecs describe-services --cluster textile-lab-cluster --services textile-lab-backend `
     --query "services[0].taskDefinition" --output text      # current revision ARN
   aws ecs list-task-definitions --family-prefix <task-family> --sort DESC --max-items 5
   ```
2. Point the service to the last known-good revision:
   ```powershell
   aws ecs update-service --cluster textile-lab-cluster --service textile-lab-backend `
     --task-definition <task-family>:<good-revision>
   ```
3. Wait for a steady state, then run RB-01:
   ```powershell
   aws ecs wait services-stable --cluster textile-lab-cluster --services textile-lab-backend
   ```
4. Record the rollback, and fix forward through the pipeline.

> A rollback works only while the earlier image still exists in ECR. Don't expire images that recent revisions reference.

## RB-05 Restart a service (same revision)

```powershell
aws ecs update-service --cluster textile-lab-cluster --service textile-lab-ai --force-new-deployment
```

Use this after rotating a secret, because secrets are read only at task start.

## RB-06 Run database migrations

> Take a manual RDS snapshot first. Run migrations **before** deploying a backend version that depends on the new schema.

```powershell
# 1. Snapshot
aws rds create-db-snapshot --db-instance-identifier textile-lab-postgres `
  --db-snapshot-identifier textile-lab-pre-migration-$(Get-Date -Format yyyyMMddHHmm)

# 2. Look up networking
$subnet = aws ec2 describe-subnets --filters "Name=tag:Name,Values=textile-lab-public-a" --query "Subnets[0].SubnetId" --output text
$sg     = "<security-group-id-used-by-the-migration-task>"

# 3. Run the migration task
aws ecs run-task --cluster textile-lab-cluster --launch-type FARGATE `
  --task-definition <migration-task-family> `
  --network-configuration "awsvpcConfiguration={subnets=[$subnet],securityGroups=[$sg],assignPublicIp=ENABLED}"

# 4. Follow its logs and confirm exit code 0
aws ecs describe-tasks --cluster textile-lab-cluster --tasks <task-arn> `
  --query "tasks[0].containers[0].{Status:lastStatus,Exit:exitCode,Reason:reason}"
```

Demo seeding is a separate, explicitly enabled step. Never seed a database holding business data.

## RB-07 Scale a service

```powershell
aws ecs update-service --cluster textile-lab-cluster --service textile-lab-frontend --desired-count 2
```

Record the change. Terraform may show the desired count as drift on the next `plan`.

## RB-08 Pause the environment to reduce cost

```powershell
foreach ($svc in "textile-lab-frontend","textile-lab-backend","textile-lab-ai") {
  aws ecs update-service --cluster textile-lab-cluster --service $svc --desired-count 0
}
aws rds stop-db-instance --db-instance-identifier textile-lab-postgres
```

- The **ALB, its public IPv4 addresses, storage, snapshots and logs keep billing** while paused.
- AWS automatically restarts a stopped RDS instance after seven days.
- To resume, start the database first, wait for `available`, then set each service's desired count back to `1`.

## RB-09 Rotate the internal AI API key

1. Write a new value to the secret in Secrets Manager.
2. Restart **both** `textile-lab-ai` and `textile-lab-backend` (RB-05), so both pick up the same value.
3. Check that AI requests succeed and that old-key requests are rejected.
