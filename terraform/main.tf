data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }

  filter {
    name   = "default-for-az"
    values = ["true"]
  }
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name = "name"
    values = [
      "ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"
    ]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_key_pair" "cropqueue" {
  key_name   = "cropqueue-key"
  public_key = file(pathexpand(var.public_key_path))

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [public_key]
  }
}

resource "aws_security_group" "cropqueue" {
  name        = "cropqueue-security-group"
  description = "Security group for CropQueue server"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH from trusted laptop network"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = distinct(concat([var.allowed_ssh_cidr], var.additional_ssh_cidrs))
  }

  dynamic "ingress" {
    for_each = var.enable_public_https ? toset(["80", "443"]) : toset([])

    content {
      description = "Public web access"
      from_port   = tonumber(ingress.value)
      to_port     = tonumber(ingress.value)
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
    }
  }

  egress {
    description = "Allow outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "cropqueue-security-group"
  }
}

resource "aws_instance" "cropqueue" {

  lifecycle {
    prevent_destroy = true
  }

  ami           = "ami-02c7ddeb07637b5bf"
  instance_type = var.instance_type

  subnet_id = sort(data.aws_subnets.default.ids)[0]

  associate_public_ip_address = true

  key_name = aws_key_pair.cropqueue.key_name

  vpc_security_group_ids = [
    aws_security_group.cropqueue.id
  ]

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.volume_size
    encrypted             = true
    delete_on_termination = true
  }

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  credit_specification {
    cpu_credits = "standard"
  }

  tags = {
    Name = "cropqueue-server"
  }
}
