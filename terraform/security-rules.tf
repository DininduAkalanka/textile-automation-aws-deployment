locals {
  service_connections = {
    alb_frontend = {
      source = "alb"
      target = "frontend"
      port   = 3000
    }

    alb_backend = {
      source = "alb"
      target = "backend"
      port   = 3001
    }

    frontend_backend = {
      source = "frontend"
      target = "backend"
      port   = 3001
    }

    backend_ai = {
      source = "backend"
      target = "ai"
      port   = 8000
    }

    backend_redis = {
      source = "backend"
      target = "redis"
      port   = 6379
    }

    backend_database = {
      source = "backend"
      target = "database"
      port   = 5432
    }

    ai_database = {
      source = "ai"
      target = "database"
      port   = 5432
    }
  }

  firewall_tags = {
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

resource "aws_vpc_security_group_ingress_rule" "alb_public" {
  for_each = {
    http  = 80
    https = 443
  }

  security_group_id = aws_security_group.lab["alb"].id

  cidr_ipv4   = "0.0.0.0/0"
  ip_protocol = "tcp"
  from_port   = each.value
  to_port     = each.value

  description = "Public ${each.key} access"

  tags = merge(local.firewall_tags, {
    Name = "textile-lab-${each.key}"
  })
}

resource "aws_vpc_security_group_ingress_rule" "internal" {
  for_each = local.service_connections

  security_group_id = aws_security_group.lab[each.value.target].id

  referenced_security_group_id = aws_security_group.lab[each.value.source].id

  ip_protocol = "tcp"
  from_port   = each.value.port
  to_port     = each.value.port

  description = each.key

  tags = merge(local.firewall_tags, {
    Name = "textile-lab-${each.key}-ingress"
  })
}

resource "aws_vpc_security_group_egress_rule" "internal" {
  for_each = local.service_connections

  security_group_id = aws_security_group.lab[each.value.source].id

  referenced_security_group_id = aws_security_group.lab[each.value.target].id

  ip_protocol = "tcp"
  from_port   = each.value.port
  to_port     = each.value.port

  description = each.key

  tags = merge(local.firewall_tags, {
    Name = "textile-lab-${each.key}-egress"
  })
}