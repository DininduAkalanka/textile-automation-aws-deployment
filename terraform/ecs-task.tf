resource "aws_ecs_task_definition" "smoke" {
  family                   = "textile-lab-smoke"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"

  cpu    = "256"
  memory = "512"

  execution_role_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/textile-lab-ecs-execution-role"

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64"
  }

  container_definitions = jsonencode([
    {
      name      = "backend-smoke"
      image     = "${data.aws_caller_identity.current.account_id}.dkr.ecr.ap-southeast-1.amazonaws.com/textile-lab/backend:lab-v1"
      essential = true

      entryPoint = ["node"]
      command    = ["--version"]
    }
  ])

  tags = {
    Name        = "textile-lab-smoke"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

output "smoke_task_definition_arn" {
  value = aws_ecs_task_definition.smoke.arn
}