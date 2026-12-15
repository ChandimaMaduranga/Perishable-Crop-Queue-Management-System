variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.small"
}

variable "volume_size" {
  description = "Root disk size in GB"
  type        = number
  default     = 20
}

variable "allowed_ssh_cidr" {
  description = "Trusted public IPv4 address for SSH"
  type        = string

  validation {
    condition = (
      can(cidrnetmask(var.allowed_ssh_cidr)) &&
      endswith(var.allowed_ssh_cidr, "/32")
    )
    error_message = "SSH access must use a single IPv4 address with /32."
  }
}

variable "public_key_path" {
  description = "SSH public key file path"
  type        = string
  default     = "~/.ssh/cropqueue-aws.pub"
}

variable "enable_public_https" {
  description = "Enable public HTTP and HTTPS access"
  type        = bool
  default     = false
}

variable "additional_ssh_cidrs" {
  description = "Additional trusted SSH networks"
  type        = list(string)
  default     = []
}
