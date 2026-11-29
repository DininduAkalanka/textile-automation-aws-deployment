resource "aws_lb_target_group" "backend" {
  name        = "textile-lab-backend-tg"
  port        = 3001
  protocol    = "HTTP"
  target_type = "ip"
  vpc_id      = aws_vpc.lab.id

  health_check {
    enabled             = true
    path                = "/api/v1/health"
    protocol            = "HTTP"
    matcher             = "200"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  tags = {
    Name        = "textile-lab-backend-tg"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

resource "aws_lb_listener_rule" "backend_public" {
  listener_arn = aws_lb_listener.http.arn
  priority     = 100

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.backend.arn
  }

  condition {
    path_pattern {
      values = [
        "/api/v1/products",
        "/api/v1/products/*",
        "/api/v1/health"
      ]
    }
  }

  condition {
    http_request_method {
      values = ["GET", "HEAD"]
    }
  }
}

resource "aws_lb_listener_rule" "backend_restricted" {
  listener_arn = aws_lb_listener.http.arn
  priority     = 200

  action {
    type = "fixed-response"

    fixed_response {
      content_type = "application/json"
      message_body = "{\"message\":\"API route not publicly enabled\"}"
      status_code  = "403"
    }
  }

  condition {
    path_pattern {
      values = ["/api/v1", "/api/v1/*"]
    }
  }
}

output "backend_target_group_arn" {
  value = aws_lb_target_group.backend.arn
}