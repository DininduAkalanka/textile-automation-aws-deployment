locals {
  routing_tags = {
    Project     = "textile-aws-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

resource "aws_internet_gateway" "lab" {
  vpc_id = aws_vpc.lab.id

  tags = merge(local.routing_tags, {
    Name = "textile-lab-igw"
  })
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.lab.id

  tags = merge(local.routing_tags, {
    Name = "textile-lab-public-rt"
    Tier = "public"
  })
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.lab.id
}

resource "aws_route_table" "application" {
  vpc_id = aws_vpc.lab.id

  tags = merge(local.routing_tags, {
    Name = "textile-lab-app-rt"
    Tier = "application"
  })
}

resource "aws_route_table" "database" {
  vpc_id = aws_vpc.lab.id

  tags = merge(local.routing_tags, {
    Name = "textile-lab-db-rt"
    Tier = "database"
  })
}

resource "aws_route_table_association" "public" {
  for_each = toset(["public-a", "public-b"])

  subnet_id      = aws_subnet.lab[each.key].id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "application" {
  for_each = toset(["app-a", "app-b"])

  subnet_id      = aws_subnet.lab[each.key].id
  route_table_id = aws_route_table.application.id
}

resource "aws_route_table_association" "database" {
  for_each = toset(["db-a", "db-b"])

  subnet_id      = aws_subnet.lab[each.key].id
  route_table_id = aws_route_table.database.id
}

output "internet_gateway_id" {
  value = aws_internet_gateway.lab.id
}

output "route_table_ids" {
  value = {
    public      = aws_route_table.public.id
    application = aws_route_table.application.id
    database    = aws_route_table.database.id
  }
}