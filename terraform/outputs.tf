output "instance_id" {
  description = "CropQueue EC2 instance ID"
  value       = aws_instance.cropqueue.id
}

output "public_ip" {
  description = "CropQueue server public IPv4"
  value       = aws_instance.cropqueue.public_ip
}

output "ssh_user" {
  description = "Ubuntu SSH username"
  value       = "ubuntu"
}
