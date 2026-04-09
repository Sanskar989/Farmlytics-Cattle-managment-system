variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
}

variable "name_prefix" {
  description = "Prefix for resource names"
  type        = string
}

variable "subnet_ids" {
  description = "List of subnet IDs for the node group (private app subnets)"
  type        = list(string)
}

variable "instance_types" {
  description = "List of EC2 instance types for the node group"
  type        = list(string)
  default     = ["t4g.medium"]
}

variable "ami_type" {
  description = "AMI type for the node group (AL2023_ARM_64_STANDARD for ARM)"
  type        = string
  default     = "AL2023_ARM_64_STANDARD"
}

variable "capacity_type" {
  description = "Capacity type for the node group (ON_DEMAND or SPOT)"
  type        = string
  default     = "ON_DEMAND"
  validation {
    condition     = contains(["ON_DEMAND", "SPOT"], var.capacity_type)
    error_message = "Capacity type must be ON_DEMAND or SPOT."
  }
}

variable "min_size" {
  description = "Minimum number of nodes"
  type        = number
  default     = 1
}

variable "desired_size" {
  description = "Desired number of nodes"
  type        = number
  default     = 2
}

variable "max_size" {
  description = "Maximum number of nodes"
  type        = number
  default     = 3
}

variable "disk_size" {
  description = "Disk size in GB for worker nodes"
  type        = number
  default     = 30
}

variable "tags" {
  description = "Tags to apply to node group resources"
  type        = map(string)
  default     = {}
}
