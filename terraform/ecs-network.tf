resource "aws_security_group" "ecs_smoke" {
  name        = "textile-lab-ecs-smoke"
  description = "Outbound connectivity for ECS smoke test"
  vpc_id      = aws_vpc.lab.id

  tags = {
    Name        = "textile-lab-ecs-smoke"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

resource "aws_vpc_security_group_egress_rule" "ecs_smoke_https" {
  security_group_id = aws_security_group.ecs_smoke.id

  cidr_ipv4   = "0.0.0.0/0"
  from_port   = 443
  to_port     = 443
  ip_protocol = "tcp"

  tags = {
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

output "ecs_smoke_security_group_id" {
  value = aws_security_group.ecs_smoke.id
}




resource "aws_vpc_security_group_egress_rule" "ecs_smoke_postgres" {
  security_group_id = aws_security_group.ecs_smoke.id

  referenced_security_group_id = aws_security_group.lab["database"].id

  from_port   = 5432
  to_port     = 5432
  ip_protocol = "tcp"

  tags = {
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

resource "aws_vpc_security_group_ingress_rule" "database_from_ecs_smoke" {
  security_group_id = aws_security_group.lab["database"].id

  referenced_security_group_id = aws_security_group.ecs_smoke.id

  from_port   = 5432
  to_port     = 5432
  ip_protocol = "tcp"

  tags = {
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}