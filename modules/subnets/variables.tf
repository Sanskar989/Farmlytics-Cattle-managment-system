variable "vpc_id" {
  description = "The ID of the VPC"
  type        = string
}

variable "name_prefix" {
  description = "Prefix for subnet names"
  type        = string
}

variable "availability_zones" {
  description = "List of availability zones"
  type        = list(string)
}

variable "public_subnet_count" {
  description = "Number of public subnets"
  type        = number
  default     = 2
}

variable "private_app_subnet_count" {
  description = "Number of private application subnets"
  type        = number
  default     = 2
}

variable "private_db_subnet_count" {
  description = "Number of private database subnets"
  type        = number
  default     = 2
}

variable "public_subnet_cidrs" {
  description = "List of CIDR blocks for public subnets"
  type        = list(string)
}

variable "private_app_subnet_cidrs" {
  description = "List of CIDR blocks for private application subnets"
  type        = list(string)
}

variable "private_db_subnet_cidrs" {
  description = "List of CIDR blocks for private database subnets"
  type        = list(string)
}

variable "enable_ipv6" {
  description = "Enable IPv6 support for subnets"
  type        = bool
  default     = true
}

variable "assign_ipv6_address_on_creation" {
  description = "Assign IPv6 address on creation for subnets"
  type        = bool
  default     = true
}

variable "vpc_ipv6_cidr_block" {
  description = "The IPv6 CIDR block of the VPC"
  type        = string
  default     = ""
}

variable "cluster_name" {
  description = "EKS cluster name for subnet tagging (empty = no EKS tags)"
  type        = string
  default     = ""
}

variable "tags" {
  description = "Tags to apply to subnets"
  type        = map(string)
  default     = {}
}
