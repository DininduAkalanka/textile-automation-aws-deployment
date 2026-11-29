
resource "aws_ecs_service" "backend" {
  name            = "textile-lab-backend"
  cluster         = aws_ecs_cluster.lab.arn
  task_definition = aws_ecs_task_definition.backend.arn

  # GitHub Actions manages backend application releases.
  # Terraform manages the underlying AWS infrastructure.
  lifecycle {
    ignore_changes = [
      task_definition
    ]
  }

  desired_count    = 1
  launch_type      = "FARGATE"
  platform_version = "1.4.0"

  deployment_minimum_healthy_percent = 0
  deployment_maximum_percent         = 100

  health_check_grace_period_seconds = 120

  deployment_circuit_breaker {
    enable   = true
    rollback = false
  }

  network_configuration {
    subnets = [
      aws_subnet.lab["public-a"].id,
      aws_subnet.lab["public-b"].id
    ]

    security_groups = [
      aws_security_group.lab["backend"].id
    ]

    assign_public_ip = true
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.backend.arn
    container_name   = "backend"
    container_port   = 3001
  }

  service_registries {
    registry_arn = aws_service_discovery_service.backend.arn
  }

  enable_execute_command = false

  depends_on = [
    aws_lb_listener_rule.backend_public
  ]

  tags = {
    Name        = "textile-lab-backend"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

output "backend_service_name" {
  value = aws_ecs_service.backend.name
}
