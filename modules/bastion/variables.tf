variable "vpc_id" {
  description = "The ID of the VPC"
  type        = string
}

variable "public_subnet_ids" {
  description = "List of public subnet IDs"
  type        = list(string)
}

variable "name_prefix" {
  description = "Prefix for bastion host resources"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type for bastion host"
  type        = string
  default     = "t4g.micro"
}

variable "key_name" {
  description = "Name of the EC2 key pair to use"
  type        = string
  default     = ""
}

variable "enable_ssh" {
  description = "Enable SSH access to bastion host"
  type        = bool
  default     = false
}

variable "allowed_cidr_blocks" {
  description = "List of CIDR blocks allowed to access the bastion host (empty list = no access)"
  type        = list(string)
  default     = []
}

variable "allowed_ipv6_cidr_blocks" {
  description = "List of IPv6 CIDR blocks allowed to access the bastion host (empty list = no access)"
  type        = list(string)
  default     = []
}

variable "enable_ipv6" {
  description = "Enable IPv6 support for bastion host"
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags to apply to bastion host resources"
  type        = map(string)
  default     = {}
}
