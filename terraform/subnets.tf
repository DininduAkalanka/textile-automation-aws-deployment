locals {
  lab_subnets = {
    public-a = {
      cidr = "10.20.1.0/24"
      az   = "ap-southeast-1a"
      tier = "public"
    }

    public-b = {
      cidr = "10.20.2.0/24"
      az   = "ap-southeast-1b"
      tier = "public"
    }

    app-a = {
      cidr = "10.20.11.0/24"
      az   = "ap-southeast-1a"
      tier = "application"
    }

    app-b = {
      cidr = "10.20.12.0/24"
      az   = "ap-southeast-1b"
      tier = "application"
    }

    db-a = {
      cidr = "10.20.21.0/24"
      az   = "ap-southeast-1a"
      tier = "database"
    }

    db-b = {
      cidr = "10.20.22.0/24"
      az   = "ap-southeast-1b"
      tier = "database"
    }
  }
}

resource "aws_subnet" "lab" {
  for_each = local.lab_subnets

  vpc_id                  = aws_vpc.lab.id
  cidr_block              = each.value.cidr
  availability_zone       = each.value.az
  map_public_ip_on_launch = false

  tags = {
    Name        = "textile-lab-${each.key}"
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
    Tier        = each.value.tier
  }
}

output "subnet_ids" {
  description = "IDs of the textile lab subnets"
  value = {
    for name, subnet in aws_subnet.lab :
    name => subnet.id
  }
}