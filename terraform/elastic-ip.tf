resource "aws_eip" "cropqueue" {
  domain   = "vpc"
  instance = aws_instance.cropqueue.id

  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name = "cropqueue-elastic-ip"
  }
}
