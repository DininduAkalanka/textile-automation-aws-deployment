locals {
  ecr_services = toset([
    "frontend",
    "backend",
    "ai"
  ])
}

resource "aws_ecr_repository" "lab" {
  for_each = local.ecr_services

  name                 = "textile-lab/${each.key}"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = false

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = {
    Name        = "textile-lab-${each.key}-ecr"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

output "ecr_repository_urls" {
  description = "Private ECR repository URLs"

  value = {
    for name, repo in aws_ecr_repository.lab :
    name => repo.repository_url
  }
}