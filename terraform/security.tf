locals {
  security_groups = {
    alb      = "Public load balancer"
    frontend = "Next.js frontend"
    backend  = "NestJS backend"
    ai       = "FastAPI AI service"
    redis    = "Redis cache"
    database = "PostgreSQL database"
  }
}

resource "aws_security_group" "lab" {
  for_each = local.security_groups

  name        = "textile-lab-${each.key}-sg"
  description = each.value
  vpc_id      = aws_vpc.lab.id

  tags = {
    Name        = "textile-lab-${each.key}-sg"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

output "security_group_ids" {
  description = "Security group IDs for textile lab services"

  value = {
    for name, sg in aws_security_group.lab :
    name => sg.id
  }
}