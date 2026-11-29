locals {
  backend_db_secret_arn = "arn:aws:secretsmanager:ap-southeast-1:589997396940:secret:textile-lab/app-db-credentials-IA2SR7"
  backend_secret_arn    = "arn:aws:secretsmanager:ap-southeast-1:589997396940:secret:textile-lab/backend-secrets-jJ6NhK"
}

resource "aws_cloudwatch_log_group" "backend" {
  name              = "/ecs/textile-lab-backend"
  retention_in_days = 7

  tags = {
    Name        = "textile-lab-backend-logs"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

resource "aws_ecs_task_definition" "backend" {
  family                   = "textile-lab-backend"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"

  cpu    = "512"
  memory = "1024"

  execution_role_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/textile-lab-backend-execution-role"

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64"
  }

  container_definitions = jsonencode([
    {
      name      = "backend"
      image     = "${data.aws_caller_identity.current.account_id}.dkr.ecr.ap-southeast-1.amazonaws.com/textile-lab/backend:lab-v1"
      essential = true

      workingDirectory = "/app"

      portMappings = [
        {
          containerPort = 3001
          hostPort      = 3001
          protocol      = "tcp"
        }
      ]

      environment = [
        {
          name  = "NODE_ENV"
          value = "production"
        },
        {
          name  = "PORT"
          value = "3001"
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
          name  = "JWT_EXPIRATION"
          value = "7d"
        },
        {
          name  = "FRONTEND_URL"
          value = "https://example.com"
        },
        {
          name  = "SWAGGER_ENABLED"
          value = "false"
        },
        {
          name  = "ALLOW_DEV_OTP_BYPASS"
          value = "false"
        },
        {
          name  = "AI_SERVICE_URL"
          value = "http://${aws_service_discovery_service.ai.name}.${aws_service_discovery_private_dns_namespace.lab.name}:8000"
        },
        {
          name  = "AI_TIMEOUT_MS"
          value = "15000"
        }
      ]

      secrets = [
        {
          name      = "APP_DB_SECRET"
          valueFrom = local.backend_db_secret_arn
        },
        {
          name      = "JWT_SECRET"
          valueFrom = "${local.backend_secret_arn}:JWT_SECRET::"
        },
        {
          name      = "INTERNAL_API_KEY"
          valueFrom = "${local.backend_secret_arn}:INTERNAL_API_KEY::"
        }
      ]

      entryPoint = ["dumb-init", "--", "node"]

      command = [
        "-e",
        <<-JS
          const db = JSON.parse(process.env.APP_DB_SECRET);

          if (db.username !== "textile_app" || !db.password) {
            console.error("Invalid application database credentials");
            process.exit(1);
          }

          const url =
            "postgresql://" +
            encodeURIComponent(db.username) + ":" +
            encodeURIComponent(db.password) + "@" +
            process.env.DB_HOST + ":5432/" +
            process.env.DB_NAME +
            "?schema=public&sslmode=require";

          process.env.DATABASE_URL = url;
          process.env.DIRECT_URL = url;

          delete process.env.APP_DB_SECRET;

          console.log("Starting Textile Lab NestJS backend");
          console.log("Using restricted application database user");

          require("/app/dist/main.js");
        JS
      ]

      healthCheck = {
        command = [
          "CMD",
          "node",
          "-e",
          "require('http').get('http://127.0.0.1:3001/api/v1/health',r=>process.exit(r.statusCode===200?0:1)).on('error',()=>process.exit(1))"
        ]

        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 60
      }

      logConfiguration = {
        logDriver = "awslogs"

        options = {
          awslogs-group         = aws_cloudwatch_log_group.backend.name
          awslogs-region        = "ap-southeast-1"
          awslogs-stream-prefix = "backend"
        }
      }
    }
  ])

  tags = {
    Name        = "textile-lab-backend"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

output "backend_task_definition_arn" {
  value = aws_ecs_task_definition.backend.arn
}