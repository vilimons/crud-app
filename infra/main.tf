# Provedor AWS
provider "aws" {
  region = "sa-east-1"
}

# --- VPC e Subnets ---
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
  tags       = { Name = "MainVPC" }
}

resource "aws_subnet" "public_a" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.10.0/24"
  map_public_ip_on_launch = true
  availability_zone       = "sa-east-1a"
  tags                    = { Name = "PublicSubnetA" }
}

resource "aws_subnet" "public_b" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.11.0/24"
  map_public_ip_on_launch = true
  availability_zone       = "sa-east-1b"
  tags                    = { Name = "PublicSubnetB" }
}

resource "aws_subnet" "private_a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.20.0/24"
  availability_zone = "sa-east-1a"
  tags              = { Name = "PrivateSubnetA" }
}

resource "aws_subnet" "private_b" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.21.0/24"
  availability_zone = "sa-east-1b"
  tags              = { Name = "PrivateSubnetB" }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "MainInternetGateway" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
  tags = { Name = "PublicRouteTable" }
}

resource "aws_route_table_association" "public_a" {
  subnet_id      = aws_subnet.public_a.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "public_b" {
  subnet_id      = aws_subnet.public_b.id
  route_table_id = aws_route_table.public.id
}

# --- Security Group ---
resource "aws_security_group" "allow_ec2_rds" {
  vpc_id = aws_vpc.main.id

  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/16"]
  }

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "AllowEC2RDS" }
}

# --- RDS Subnet Group ---
resource "aws_db_subnet_group" "postgres" {
  name       = "postgres-subnet-group"
  subnet_ids = [aws_subnet.private_a.id, aws_subnet.private_b.id]
  tags       = { Name = "PostgresSubnetGroup" }
}

# --- RDS PostgreSQL ---
resource "aws_db_instance" "postgres" {
  engine                     = "postgres"
  engine_version             = "16"
  instance_class             = "db.t3.micro"
  allocated_storage          = 20
  auto_minor_version_upgrade = true
  db_name                    = var.db_name
  username                   = var.db_username
  password                   = var.db_password
  publicly_accessible        = false
  multi_az                   = false
  vpc_security_group_ids     = [aws_security_group.allow_ec2_rds.id]
  db_subnet_group_name       = aws_db_subnet_group.postgres.name
  skip_final_snapshot        = true

  tags = { Name = "PostgresDBInstance" }
}

# --- EC2 Instances ---
resource "aws_instance" "web" {
  count                  = 2
  ami                    = "ami-09523541dfaa61c85"
  instance_type          = "t3.micro"
  subnet_id              = element([aws_subnet.public_a.id, aws_subnet.public_b.id], count.index)
  vpc_security_group_ids = [aws_security_group.allow_ec2_rds.id]

  user_data = templatefile("user_data.sh.tpl", {
    db_username = var.db_username,
    db_password = var.db_password,
    db_address  = aws_db_instance.postgres.address,
    db_name     = var.db_name
  })

  depends_on = [aws_db_instance.postgres]

  tags = { Name = "MyEC2Instance-${count.index + 1}" }
}
