# AWS Configuration
variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "ap-south-1"
}

# VPC Configuration
variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.99.0.0/16"
}

variable "vpc_name" {
  description = "Name tag for VPC"
  type        = string
  default     = "farmlytics-eks-vpc"
}

variable "enable_ipv6" {
  description = "Enable IPv6 support for VPC and subnets"
  type        = bool
  default     = true
}

variable "assign_ipv6_cidr_block" {
  description = "Request an IPv6 CIDR block from Amazon"
  type        = bool
  default     = true
}

variable "assign_ipv6_address_on_creation" {
  description = "Assign IPv6 address on creation for subnets"
  type        = bool
  default     = true
}

# Subnet Configuration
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

variable "public_subnet_cidr_offset" {
  description = "CIDR offset for public subnets"
  type        = number
  default     = 0
}

variable "private_app_subnet_cidr_offset" {
  description = "CIDR offset for private application subnets"
  type        = number
  default     = 2
}

variable "private_db_subnet_cidr_offset" {
  description = "CIDR offset for private database subnets"
  type        = number
  default     = 4
}

variable "subnet_cidr_bits" {
  description = "Number of bits for subnet CIDR"
  type        = number
  default     = 8
}

# Availability Zones
variable "availability_zones" {
  description = "List of availability zones to use (leave empty for auto-detection)"
  type        = list(string)
  default     = []
}

variable "az_suffixes" {
  description = "Availability zone suffixes to use (a, b, c, etc.)"
  type        = list(string)
  default     = ["a", "b"]
}

# NAT Gateway Configuration
variable "enable_nat_gateway" {
  description = "Enable NAT Gateway for private subnets"
  type        = bool
  default     = true
}

# Bastion Host Configuration
variable "enable_bastion_host" {
  description = "Enable bastion host in public subnet"
  type        = bool
  default     = true
}

variable "bastion_instance_type" {
  description = "EC2 instance type for bastion host"
  type        = string
  default     = "t4g.micro"
}

variable "bastion_key_name" {
  description = "Name of the EC2 key pair to use for bastion host"
  type        = string
  default     = ""
  validation {
    condition     = var.bastion_key_name == "" || can(regex("^[a-zA-Z0-9_-]+$", var.bastion_key_name))
    error_message = "Key name must contain only alphanumeric characters, hyphens, and underscores."
  }
}

variable "bastion_allowed_cidr_blocks" {
  description = "List of CIDR blocks allowed to access the bastion host"
  type        = list(string)
  default     = []
}

variable "bastion_allowed_ipv6_cidr_blocks" {
  description = "List of IPv6 CIDR blocks allowed to access the bastion host"
  type        = list(string)
  default     = []
}

# EKS Configuration
variable "eks_cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
  default     = "farmlytics-eks-cluster"
}

variable "eks_cluster_version" {
  description = "Kubernetes version for the EKS cluster"
  type        = string
  default     = "1.33"
}

variable "eks_endpoint_private_access" {
  description = "Enable private API server endpoint"
  type        = bool
  default     = true
}

variable "eks_endpoint_public_access" {
  description = "Enable public API server endpoint"
  type        = bool
  default     = true
}

variable "eks_node_instance_types" {
  description = "List of EC2 instance types for the EKS node group"
  type        = list(string)
  default     = ["t4g.medium"]
}

variable "eks_node_min_size" {
  description = "Minimum number of EKS worker nodes"
  type        = number
  default     = 1
}

variable "eks_node_desired_size" {
  description = "Desired number of EKS worker nodes"
  type        = number
  default     = 2
}

variable "eks_node_max_size" {
  description = "Maximum number of EKS worker nodes"
  type        = number
  default     = 3
}

variable "eks_node_disk_size" {
  description = "Disk size in GB for EKS worker nodes"
  type        = number
  default     = 30
}

variable "eks_node_capacity_type" {
  description = "Capacity type for EKS nodes (ON_DEMAND or SPOT)"
  type        = string
  default     = "ON_DEMAND"
}

# Common Tags
variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default = {
    Project     = "Farmlytics"
    Environment = "POC"
    ManagedBy   = "Terraform"
    Owner       = "Infrastructure Team"
  }
}

# Project specific tags
variable "project_tags" {
  description = "Project specific tags"
  type        = map(string)
  default = {
    ProjectName = "Farmlytics"
    ProjectType = "POC"
    CostCenter  = "Farmlytics-POC"
  }
}

# S3 Configuration
variable "enable_s3" {
  description = "Enable S3 bucket for cattle data"
  type        = bool
  default     = true
}

variable "enable_s3_website" {
  description = "Enable S3 static website hosting for the frontend dashboard"
  type        = bool
  default     = true
}

# DynamoDB Configuration
variable "enable_dynamodb" {
  description = "Enable DynamoDB table for cattle telemetry"
  type        = bool
  default     = true
}

variable "dynamodb_table_name" {
  description = "Name of the DynamoDB table"
  type        = string
  default     = "CattleTelemetry"
}

# SQS Configuration
variable "enable_sqs" {
  description = "Enable SQS queue for cattle telemetry"
  type        = bool
  default     = true
}

# Lambda Configuration
variable "enable_lambda" {
  description = "Enable Lambda function for cattle telemetry processing"
  type        = bool
  default     = true
}

variable "lambda_timeout" {
  description = "Lambda function timeout in seconds"
  type        = number
  default     = 30
}

variable "lambda_memory_size" {
  description = "Lambda function memory size in MB"
  type        = number
  default     = 128
}

# Query Lambda Configuration
variable "enable_lambda_query" {
  description = "Enable query Lambda function for cattle telemetry"
  type        = bool
  default     = true
}

# API Gateway Configuration
variable "enable_api_gateway" {
  description = "Enable API Gateway for cattle telemetry query"
  type        = bool
  default     = true
}

# CloudWatch Configuration
variable "enable_cloudwatch" {
  description = "Enable CloudWatch alarms and dashboard for Lambda functions"
  type        = bool
  default     = true
}

# Monitoring Configuration (Prometheus + Grafana + Alertmanager)
variable "enable_monitoring" {
  description = "Enable Prometheus, Grafana, and Alertmanager monitoring stack on EKS"
  type        = bool
  default     = true
}

variable "grafana_admin_password" {
  description = "Admin password for Grafana dashboard"
  type        = string
  sensitive   = true
  default     = "FarmlyticsAdmin123!"
}

variable "grafana_service_type" {
  description = "Kubernetes service type for Grafana (LoadBalancer, ClusterIP, NodePort)"
  type        = string
  default     = "LoadBalancer"
}

variable "prometheus_retention" {
  description = "How long to retain Prometheus metrics data"
  type        = string
  default     = "10d"
}

variable "enable_alertmanager" {
  description = "Enable Alertmanager for pod alert routing"
  type        = bool
  default     = true
}

# ============================================================================
# Alerts Configuration
# ============================================================================

variable "alert_email" {
  description = "Email address to receive critical livestock health alerts"
  type        = string
  default     = "sanskargoyal00@gmail.com" 
}

# Simulator Configuration
variable "enable_simulator" {
  description = "Enable the cattle health simulator (EventBridge + Lambda)"
  type        = bool
  default     = true
}
