resource "aws_service_discovery_private_dns_namespace" "lab" {
  name        = "textile-lab.internal"
  description = "Private DNS for Textile Lab ECS services"
  vpc         = aws_subnet.lab["public-a"].vpc_id

  tags = {
    Name        = "textile-lab.internal"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

resource "aws_service_discovery_service" "ai" {
  name = "ai"

  dns_config {
    namespace_id = aws_service_discovery_private_dns_namespace.lab.id

    routing_policy = "MULTIVALUE"

    dns_records {
      ttl  = 10
      type = "A"
    }
  }

  health_check_custom_config {
    failure_threshold = 1
  }

  tags = {
    Name        = "textile-lab-ai-discovery"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

output "ai_internal_url" {
  value = "http://ai.textile-lab.internal:8000"
}