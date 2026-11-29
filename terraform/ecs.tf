resource "aws_ecs_cluster" "lab" {
  name = "textile-lab-cluster"

  setting {
    name  = "containerInsights"
    value = "disabled"
  }

  tags = {
    Name        = "textile-lab-cluster"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

output "ecs_cluster_name" {
  description = "Textile lab ECS cluster name"
  value       = aws_ecs_cluster.lab.name
}

output "ecs_cluster_arn" {
  description = "Textile lab ECS cluster ARN"
  value       = aws_ecs_cluster.lab.arn
}