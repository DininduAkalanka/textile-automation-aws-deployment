resource "aws_db_subnet_group" "lab" {
  name        = "textile-lab-db-subnets"
  description = "Private database subnets for textile AWS lab"

  subnet_ids = [
    aws_subnet.lab["db-a"].id,
    aws_subnet.lab["db-b"].id
  ]

  tags = {
    Name        = "textile-lab-db-subnets"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

output "db_subnet_group_name" {
  description = "RDS database subnet group"
  value       = aws_db_subnet_group.lab.name
}