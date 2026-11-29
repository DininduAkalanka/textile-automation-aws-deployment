
resource "aws_cloudwatch_log_group" "frontend" {
  name              = "/ecs/textile-lab-frontend"
  retention_in_days = 7

  tags = {
    Name        = "textile-lab-frontend-logs"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

resource "aws_vpc_security_group_egress_rule" "frontend_https" {
  security_group_id = aws_security_group.lab["frontend"].id
  description       = "Allow ECR image pulls and CloudWatch logs"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_ecs_task_definition" "frontend" {
  family                   = "textile-lab-frontend"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"

  cpu    = "512"
  memory = "1024"

  execution_role_arn = "arn:aws:iam::589997396940:role/textile-lab-frontend-execution-role"

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64"
  }

  container_definitions = jsonencode([
    {
      name      = "frontend"
      image     = "${aws_ecr_repository.lab["frontend"].repository_url}:lab-v1"
      essential = true

      portMappings = [
        {
          containerPort = 3000
          hostPort      = 3000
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
          value = "3000"
        },
        {
          name  = "HOSTNAME"
          value = "0.0.0.0"
        },
        {
          name  = "NEXT_TELEMETRY_DISABLED"
          value = "1"
        },
        {
          name  = "NEXT_PUBLIC_API_URL"
          value = "http://${aws_lb.lab.dns_name}/api/v1"
        },
        {
          name  = "NEXT_PUBLIC_SITE_URL"
          value = "http://${aws_lb.lab.dns_name}"
        },
        {
          name  = "INTERNAL_BACKEND_URL"
          value = "http://${aws_service_discovery_service.backend.name}.${aws_service_discovery_private_dns_namespace.lab.name}:3001"
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"

        options = {
          awslogs-group         = aws_cloudwatch_log_group.frontend.name
          awslogs-region        = "ap-southeast-1"
          awslogs-stream-prefix = "frontend"
        }
      }
    }
  ])

  tags = {
    Name        = "textile-lab-frontend"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

resource "aws_ecs_service" "frontend" {
  name            = "textile-lab-frontend"
  cluster         = aws_ecs_cluster.lab.id
  task_definition = aws_ecs_task_definition.frontend.arn

  # GitHub Actions manages application task revisions.
  # Terraform manages the underlying infrastructure.
  lifecycle {
    ignore_changes = [
      task_definition
    ]
  }

  desired_count    = 1
  launch_type      = "FARGATE"
  platform_version = "1.4.0"

  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200

  health_check_grace_period_seconds = 120

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  network_configuration {
    subnets = [
      aws_subnet.lab["public-a"].id,
      aws_subnet.lab["public-b"].id
    ]

    security_groups = [
      aws_security_group.lab["frontend"].id
    ]

    assign_public_ip = true
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.frontend.arn
    container_name   = "frontend"
    container_port   = 3000
  }

  enable_execute_command = false

  depends_on = [
    aws_lb_listener.http,
    aws_lb_listener_rule.backend_public,
    aws_vpc_security_group_egress_rule.frontend_https,
    aws_ecs_service.backend
  ]

  tags = {
    Name        = "textile-lab-frontend"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

output "frontend_task_definition_arn" {
  value = aws_ecs_task_definition.frontend.arn
}

output "frontend_service_name" {
  value = aws_ecs_service.frontend.name
}

output "frontend_internal_backend_url" {
  value = "http://${aws_service_discovery_service.backend.name}.${aws_service_discovery_private_dns_namespace.lab.name}:3001"
}
