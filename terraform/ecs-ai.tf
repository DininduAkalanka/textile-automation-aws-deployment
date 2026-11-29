locals {
  ai_internal_api_secret_arn = "arn:aws:secretsmanager:ap-southeast-1:589997396940:secret:textile-lab/internal-api-key-MmTJi6"
}

resource "aws_cloudwatch_log_group" "ai" {
  name              = "/ecs/textile-lab-ai"
  retention_in_days = 7

  tags = {
    Name        = "textile-lab-ai-logs"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

resource "aws_ecs_task_definition" "ai" {
  family                   = "textile-lab-ai"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"

  cpu    = "512"
  memory = "1024"

  execution_role_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/textile-lab-ai-execution-role"

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64"
  }

  container_definitions = jsonencode([
    {
      name      = "ai"
      image     = "${data.aws_caller_identity.current.account_id}.dkr.ecr.ap-southeast-1.amazonaws.com/textile-lab/ai:lab-v1"
      essential = true

      workingDirectory = "/app"

      portMappings = [
        {
          containerPort = 8000
          hostPort      = 8000
          protocol      = "tcp"
        }
      ]

      environment = [
        {
          name  = "ENVIRONMENT"
          value = "production"
        },
        {
          name  = "NODE_ENV"
          value = "production"
        },
        {
          name  = "AI_ENFORCE_PROD_SECRETS"
          value = "true"
        },
        {
          name  = "AI_DOCS_ENABLED"
          value = "false"
        },
        {
          name  = "DB_HOST"
          value = aws_db_instance.lab.address
        },
        {
          name  = "DB_NAME"
          value = aws_db_instance.lab.db_name
        },
        {
          name  = "LLM_PROVIDER"
          value = "groq"
        },
        {
          name  = "LLM_API_KEY"
          value = ""
        },
        {
          name  = "PYTHONUNBUFFERED"
          value = "1"
        }
      ]

      secrets = [
        {
          name      = "AI_DB_SECRET"
          valueFrom = local.ai_db_secret_arn
        },
        {
          name      = "INTERNAL_API_KEY"
          valueFrom = "${local.ai_internal_api_secret_arn}:INTERNAL_API_KEY::"
        }
      ]

      entryPoint = ["python"]

      command = [
        "-c",
        <<-PY
          import os
          import sys
          import json
          from urllib.parse import quote

          db = json.loads(os.environ["AI_DB_SECRET"])

          if db.get("username") != "textile_ai_readonly" or not db.get("password"):
              sys.exit("Invalid AI database credentials")

          username = quote(db["username"], safe="")
          password = quote(db["password"], safe="")
          host = os.environ["DB_HOST"]
          database = quote(os.environ["DB_NAME"], safe="")

          url = (
              f"postgresql://{username}:{password}"
              f"@{host}:5432/{database}?sslmode=require"
          )

          os.environ["DATABASE_URL_READONLY"] = url

          os.environ.pop("AI_DB_SECRET", None)

          print("Starting Textile Lab FastAPI AI service")
          print("Using restricted read-only database user")

          os.execv(
              sys.executable,
              [
                  sys.executable,
                  "-m",
                  "uvicorn",
                  "app.main:app",
                  "--host",
                  "0.0.0.0",
                  "--port",
                  "8000"
              ]
          )
        PY
      ]

      healthCheck = {
        command = [
          "CMD",
          "python",
          "-c",
          "import urllib.request,json,sys; d=json.load(urllib.request.urlopen('http://127.0.0.1:8000/health',timeout=4)); sys.exit(0 if d.get('status')=='ok' and d.get('database')=='up' else 1)"
        ]

        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 60
      }

      logConfiguration = {
        logDriver = "awslogs"

        options = {
          awslogs-group         = aws_cloudwatch_log_group.ai.name
          awslogs-region        = "ap-southeast-1"
          awslogs-stream-prefix = "ai"
        }
      }
    }
  ])

  tags = {
    Name        = "textile-lab-ai"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

output "ai_task_definition_arn" {
  value = aws_ecs_task_definition.ai.arn
}