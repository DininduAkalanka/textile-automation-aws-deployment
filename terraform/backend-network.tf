resource "aws_vpc_security_group_egress_rule" "backend_https" {
  security_group_id = aws_security_group.lab["backend"].id

  description = "Allow backend outbound HTTPS for AWS services"

  cidr_ipv4   = "0.0.0.0/0"
  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443

  tags = {
    Name        = "textile-lab-backend-https"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}