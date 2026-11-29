resource "aws_db_instance" "lab" {
  identifier     = "textile-lab-postgres"
  engine         = "postgres"
  engine_version = "16"
  instance_class = "db.t4g.micro"

  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  db_name  = "textile_lab_db"
  username = "textile_lab_admin"

  manage_master_user_password = true

  port = 5432

  db_subnet_group_name = aws_db_subnet_group.lab.name

  vpc_security_group_ids = [
    aws_security_group.lab["database"].id
  ]

  publicly_accessible = false
  multi_az            = false

  backup_retention_period    = 1
  auto_minor_version_upgrade = true

  deletion_protection = false
  skip_final_snapshot = true

  tags = {
    Name        = "textile-lab-postgres"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

output "rds_endpoint" {
  description = "Private PostgreSQL endpoint"
  value       = aws_db_instance.lab.address
}

output "rds_database_name" {
  value = aws_db_instance.lab.db_name
}

output "rds_master_secret_arn" {
  value = aws_db_instance.lab.master_user_secret[0].secret_arn
}