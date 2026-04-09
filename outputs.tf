# VPC Outputs
output "vpc_id" {
  description = "The ID of the VPC"
  value       = module.vpc.vpc_id
}

output "vpc_cidr_block" {
  description = "The CIDR block of the VPC"
  value       = module.vpc.vpc_cidr_block
}

# Subnet Outputs
output "public_subnet_ids" {
  description = "List of IDs of public subnets"
  value       = module.subnets.public_subnet_ids
}

output "private_app_subnet_ids" {
  description = "List of IDs of private application subnets"
  value       = module.subnets.private_app_subnet_ids
}

output "private_db_subnet_ids" {
  description = "List of IDs of private database subnets"
  value       = module.subnets.private_db_subnet_ids
}

# NAT Gateway
output "nat_gateway_public_ip" {
  description = "The public IP address of the NAT Gateway"
  value       = module.gateways.nat_gateway_public_ip
}

# Bastion Host Outputs
output "bastion_public_ip" {
  description = "The public IP address of the bastion host"
  value       = var.enable_bastion_host ? module.bastion[0].bastion_public_ip : null
}

output "bastion_ssh_command" {
  description = "SSH command to connect to the bastion host"
  value       = var.enable_bastion_host ? module.bastion[0].bastion_ssh_command : null
}

# ECR Outputs
output "ecr_api_repository_url" {
  description = "URL of the API ECR repository"
  value       = module.ecr.api_repository_url
}

output "ecr_mqtt_repository_url" {
  description = "URL of the MQTT ECR repository"
  value       = module.ecr.mqtt_repository_url
}

# EKS Cluster Outputs
output "eks_cluster_name" {
  description = "The name of the EKS cluster"
  value       = module.eks_cluster.cluster_name
}

output "eks_cluster_endpoint" {
  description = "The endpoint for the EKS cluster API server"
  value       = module.eks_cluster.cluster_endpoint
}

output "eks_cluster_version" {
  description = "The Kubernetes version of the cluster"
  value       = module.eks_cluster.cluster_version
}

output "eks_cluster_arn" {
  description = "The ARN of the EKS cluster"
  value       = module.eks_cluster.cluster_arn
}

output "eks_kubeconfig_command" {
  description = "Command to update kubeconfig for this cluster"
  value       = module.eks_cluster.kubeconfig_command
}

# EKS Node Group Outputs
output "eks_node_group_name" {
  description = "The name of the EKS node group"
  value       = module.eks_node_group.node_group_name
}

output "eks_node_group_status" {
  description = "The status of the EKS node group"
  value       = module.eks_node_group.node_group_status
}

# Summary Output
output "infrastructure_summary" {
  description = "Summary of the EKS infrastructure"
  value = {
    vpc_id              = module.vpc.vpc_id
    vpc_cidr            = module.vpc.vpc_cidr_block
    availability_zones  = local.azs
    eks_cluster_name    = module.eks_cluster.cluster_name
    eks_cluster_version = module.eks_cluster.cluster_version
    eks_endpoint        = module.eks_cluster.cluster_endpoint
    ecr_api_repo        = module.ecr.api_repository_url
    ecr_mqtt_repo       = module.ecr.mqtt_repository_url
    bastion_enabled     = var.enable_bastion_host
    nat_gateway_enabled = var.enable_nat_gateway
    s3_enabled          = var.enable_s3
    dynamodb_enabled    = var.enable_dynamodb
    sqs_enabled         = var.enable_sqs
    lambda_enabled      = var.enable_lambda
  }
}

# S3 Outputs
output "s3_bucket_name" {
  description = "The name of the S3 bucket"
  value       = var.enable_s3 ? module.s3[0].bucket_name : null
}

output "s3_bucket_arn" {
  description = "The ARN of the S3 bucket"
  value       = var.enable_s3 ? module.s3[0].bucket_arn : null
}

# S3 Website Outputs
output "dashboard_website_endpoint" {
  description = "The HTTP endpoint for the securely hosted frontend dashboard"
  value       = var.enable_s3_website ? "http://${module.s3_website[0].website_endpoint}" : null
}

# DynamoDB Outputs
output "dynamodb_table_name" {
  description = "The name of the DynamoDB table"
  value       = var.enable_dynamodb ? module.dynamodb[0].table_name : null
}

output "dynamodb_table_arn" {
  description = "The ARN of the DynamoDB table"
  value       = var.enable_dynamodb ? module.dynamodb[0].table_arn : null
}

# SQS Outputs
output "sqs_queue_url" {
  description = "The URL of the SQS queue"
  value       = var.enable_sqs ? module.sqs[0].queue_url : null
}

output "sqs_queue_arn" {
  description = "The ARN of the SQS queue"
  value       = var.enable_sqs ? module.sqs[0].queue_arn : null
}

# Lambda Outputs
output "lambda_function_name" {
  description = "The name of the Lambda function"
  value       = var.enable_lambda ? module.lambda[0].function_name : null
}

output "lambda_function_arn" {
  description = "The ARN of the Lambda function"
  value       = var.enable_lambda ? module.lambda[0].function_arn : null
}

# Query Lambda Outputs
output "lambda_query_function_name" {
  description = "The name of the query Lambda function"
  value       = var.enable_lambda_query ? module.lambda_query[0].function_name : null
}

output "lambda_query_function_arn" {
  description = "The ARN of the query Lambda function"
  value       = var.enable_lambda_query ? module.lambda_query[0].function_arn : null
}

# API Gateway Outputs
output "api_gateway_endpoint" {
  description = "The endpoint URL of the API Gateway"
  value       = var.enable_api_gateway ? module.api_gateway[0].api_endpoint : null
}

output "api_gateway_cattle_url" {
  description = "The full URL to query cattle telemetry (GET /cattle?cattleId=...)"
  value       = var.enable_api_gateway ? module.api_gateway[0].api_url : null
}

# CloudWatch Outputs
output "cloudwatch_dashboard_name" {
  description = "The name of the CloudWatch dashboard"
  value       = var.enable_cloudwatch ? module.cloudwatch[0].dashboard_name : null
}

# Monitoring Stack Outputs (Prometheus + Grafana + Alertmanager)
output "monitoring_namespace" {
  description = "The namespace where the monitoring stack is deployed"
  value       = var.enable_monitoring ? module.monitoring[0].monitoring_namespace : null
}

output "grafana_service_type" {
  description = "The service type used for Grafana"
  value       = var.enable_monitoring ? module.monitoring[0].grafana_service_type : null
}

output "prometheus_iam_role_arn" {
  description = "IAM role ARN for Prometheus (IRSA)"
  value       = var.enable_monitoring ? module.monitoring[0].prometheus_iam_role_arn : null
}

output "monitoring_helm_status" {
  description = "Status of the kube-prometheus-stack Helm release"
  value       = var.enable_monitoring ? module.monitoring[0].helm_release_status : null
}

