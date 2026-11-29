locals {
  app_db_secret_arn = "arn:aws:secretsmanager:ap-southeast-1:589997396940:secret:textile-lab/app-db-credentials-IA2SR7"

  ai_db_secret_arn = "arn:aws:secretsmanager:ap-southeast-1:589997396940:secret:textile-lab/ai-db-credentials-sJofwh"
}

resource "aws_ecs_task_definition" "migration" {
  family                   = "textile-lab-migration"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"

  cpu    = "512"
  memory = "1024"

  execution_role_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/textile-lab-ecs-execution-role"

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64"
  }

  container_definitions = jsonencode([
    {
      name      = "migration"
      image     = "${data.aws_caller_identity.current.account_id}.dkr.ecr.ap-southeast-1.amazonaws.com/textile-lab/backend:migration-lab-v1"
      essential = true

      workingDirectory = "/app"

      environment = [
        {
          name  = "DB_HOST"
          value = aws_db_instance.lab.address
        },
        {
          name  = "DB_NAME"
          value = aws_db_instance.lab.db_name
        }
      ]

      secrets = [
        {
          name      = "RDS_MASTER_SECRET"
          valueFrom = aws_db_instance.lab.master_user_secret[0].secret_arn
        },
        {
          name      = "APP_DB_SECRET"
          valueFrom = local.app_db_secret_arn
        },
        {
          name      = "AI_DB_SECRET"
          valueFrom = local.ai_db_secret_arn
        }
      ]

      entryPoint = ["node"]

      command = [
        "-e",
        <<-JS
          const secret = JSON.parse(process.env.RDS_MASTER_SECRET);

          const url =
            "postgresql://" +
            encodeURIComponent(secret.username) + ":" +
            encodeURIComponent(secret.password) + "@" +
            process.env.DB_HOST + ":5432/" +
            process.env.DB_NAME +
            "?schema=public&sslmode=require";

          const env = {
            ...process.env,
            DATABASE_URL: url,
            DIRECT_URL: url
          };

          delete env.RDS_MASTER_SECRET;
          delete env.APP_DB_SECRET;
          delete env.AI_DB_SECRET;

          console.log("Starting Prisma database migrations");

          const result = require("child_process").spawnSync(
            "/app/node_modules/.bin/prisma",
            ["migrate", "deploy"],
            { env, stdio: "inherit" }
          );

          process.exit(result.status ?? 1);
        JS
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = "/ecs/textile-lab-migration"
          awslogs-region        = "ap-southeast-1"
          awslogs-stream-prefix = "migration"
        }
      }
    }
  ])

  tags = {
    Name        = "textile-lab-migration"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

output "migration_task_definition_arn" {
  value = aws_ecs_task_definition.migration.arn
}