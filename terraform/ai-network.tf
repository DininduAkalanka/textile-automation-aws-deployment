resource "aws_vpc_security_group_egress_rule" "ai_https" {
  security_group_id = aws_security_group.lab["ai"].id

  description = "Allow AI outbound HTTPS for AWS and LLM services"

  cidr_ipv4   = "0.0.0.0/0"
  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443

  tags = {
    Name        = "textile-lab-ai-https"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}