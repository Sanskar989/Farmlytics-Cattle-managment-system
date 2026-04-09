variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
}

variable "vpc_name" {
  description = "Name tag for VPC"
  type        = string
}

variable "enable_dns_hostnames" {
  description = "Enable DNS hostnames in VPC"
  type        = bool
  default     = true
}

variable "enable_dns_support" {
  description = "Enable DNS support in VPC"
  type        = bool
  default     = true
}

variable "enable_ipv6" {
  description = "Enable IPv6 support for VPC"
  type        = bool
  default     = true
}

variable "assign_ipv6_cidr_block" {
  description = "Request an IPv6 CIDR block from Amazon"
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags to apply to VPC"
  type        = map(string)
  default     = {}
}
