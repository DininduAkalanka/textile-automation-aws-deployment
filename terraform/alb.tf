resource "aws_lb" "lab" {
  name               = "textile-lab-alb"
  internal           = false
  load_balancer_type = "application"

  security_groups = [
    aws_security_group.lab["alb"].id
  ]

  subnets = [
    aws_subnet.lab["public-a"].id,
    aws_subnet.lab["public-b"].id
  ]

  enable_deletion_protection = false

  tags = {
    Name        = "textile-lab-alb"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

resource "aws_lb_target_group" "frontend" {
  name        = "textile-lab-frontend-tg"
  port        = 3000
  protocol    = "HTTP"
  target_type = "ip"
  vpc_id      = aws_vpc.lab.id

  health_check {
    enabled             = true
    path                = "/"
    protocol            = "HTTP"
    matcher             = "200-399"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  tags = {
    Name        = "textile-lab-frontend-tg"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.lab.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.frontend.arn
  }
}

output "alb_dns_name" {
  description = "Application Load Balancer DNS"
  value       = aws_lb.lab.dns_name
}

output "alb_url" {
  description = "Textile lab website URL"
  value       = "http://${aws_lb.lab.dns_name}"
}