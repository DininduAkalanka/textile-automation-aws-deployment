resource "aws_ecs_service" "ai" {
  name            = "textile-lab-ai"
  cluster         = aws_ecs_cluster.lab.arn
  task_definition = aws_ecs_task_definition.ai.arn

  desired_count    = 1
  launch_type      = "FARGATE"
  platform_version = "1.4.0"

  deployment_minimum_healthy_percent = 0
  deployment_maximum_percent         = 100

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
      aws_security_group.lab["ai"].id
    ]

    assign_public_ip = true
  }

  service_registries {
    registry_arn = aws_service_discovery_service.ai.arn
  }

  enable_execute_command = false

  tags = {
    Name        = "textile-lab-ai"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

output "ai_service_name" {
  value = aws_ecs_service.ai.name
}