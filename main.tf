# Data sources
data "aws_availability_zones" "available" {
  state = "available"
}

# Local values for computed values
locals {
  # Merge common tags with project tags
  all_tags = merge(var.common_tags, var.project_tags)

  # Get availability zones dynamically based on region and suffixes
  azs = length(var.availability_zones) > 0 ? var.availability_zones : [
    for suffix in var.az_suffixes :
    "${var.aws_region}${suffix}"
  ]

  # Calculate subnet CIDRs for /24 subnets
  public_subnet_cidrs = [
    for i in range(var.public_subnet_count) :
    cidrsubnet(var.vpc_cidr, var.subnet_cidr_bits, var.public_subnet_cidr_offset + i)
  ]

  private_app_subnet_cidrs = [
    for i in range(var.private_app_subnet_count) :
    cidrsubnet(var.vpc_cidr, var.subnet_cidr_bits, var.private_app_subnet_cidr_offset + i)
  ]

  private_db_subnet_cidrs = [
    for i in range(var.private_db_subnet_count) :
    cidrsubnet(var.vpc_cidr, var.subnet_cidr_bits, var.private_db_subnet_cidr_offset + i)
  ]
}

# VPC Module
module "vpc" {
  source = "./modules/vpc"

  vpc_cidr               = var.vpc_cidr
  vpc_name               = var.vpc_name
  enable_dns_hostnames   = true
  enable_dns_support     = true
  enable_ipv6            = var.enable_ipv6
  assign_ipv6_cidr_block = var.assign_ipv6_cidr_block
  tags                   = local.all_tags
}

# Subnets Module (with EKS tags)
module "subnets" {
  source = "./modules/subnets"

  vpc_id                          = module.vpc.vpc_id
  name_prefix                     = var.vpc_name
  availability_zones              = local.azs
  public_subnet_count             = var.public_subnet_count
  private_app_subnet_count        = var.private_app_subnet_count
  private_db_subnet_count         = var.private_db_subnet_count
  public_subnet_cidrs             = local.public_subnet_cidrs
  private_app_subnet_cidrs        = local.private_app_subnet_cidrs
  private_db_subnet_cidrs         = local.private_db_subnet_cidrs
  enable_ipv6                     = var.enable_ipv6
  assign_ipv6_address_on_creation = var.assign_ipv6_address_on_creation
  vpc_ipv6_cidr_block             = module.vpc.vpc_ipv6_cidr_block
  cluster_name                    = var.eks_cluster_name
  tags                            = local.all_tags
}

# Gateways Module
module "gateways" {
  source = "./modules/gateways"

  vpc_id             = module.vpc.vpc_id
  name_prefix        = var.vpc_name
  public_subnet_ids  = module.subnets.public_subnet_ids
  enable_nat_gateway = var.enable_nat_gateway
  tags               = local.all_tags
}

# Routing Module
module "routing" {
  source = "./modules/routing"

  vpc_id                 = module.vpc.vpc_id
  name_prefix            = var.vpc_name
  internet_gateway_id    = module.gateways.internet_gateway_id
  nat_gateway_id         = module.gateways.nat_gateway_id
  enable_nat_gateway     = var.enable_nat_gateway
  enable_ipv6            = var.enable_ipv6
  public_subnet_ids      = module.subnets.public_subnet_ids
  private_app_subnet_ids = module.subnets.private_app_subnet_ids
  private_db_subnet_ids  = module.subnets.private_db_subnet_ids
  tags                   = local.all_tags
}

# Bastion Host Module
module "bastion" {
  count  = var.enable_bastion_host ? 1 : 0
  source = "./modules/bastion"

  vpc_id                   = module.vpc.vpc_id
  public_subnet_ids        = module.subnets.public_subnet_ids
  name_prefix              = var.vpc_name
  instance_type            = var.bastion_instance_type
  key_name                 = var.bastion_key_name
  enable_ssh               = true
  allowed_cidr_blocks      = var.bastion_allowed_cidr_blocks
  allowed_ipv6_cidr_blocks = var.bastion_allowed_ipv6_cidr_blocks
  enable_ipv6              = var.enable_ipv6
  tags                     = local.all_tags
}

# ECR Module
module "ecr" {
  source = "./modules/ecr"

  name_prefix = var.eks_cluster_name
  tags        = local.all_tags
}

# EKS Cluster Module
module "eks_cluster" {
  source = "./modules/eks-cluster"

  vpc_id          = module.vpc.vpc_id
  vpc_cidr        = var.vpc_cidr
  subnet_ids      = module.subnets.private_app_subnet_ids
  name_prefix     = var.vpc_name
  cluster_name    = var.eks_cluster_name
  cluster_version = var.eks_cluster_version

  endpoint_private_access = var.eks_endpoint_private_access
  endpoint_public_access  = var.eks_endpoint_public_access

  tags = local.all_tags
}

# EKS Node Group Module
module "eks_node_group" {
  source = "./modules/eks-node-group"

  cluster_name   = module.eks_cluster.cluster_name
  name_prefix    = var.vpc_name
  subnet_ids     = module.subnets.private_app_subnet_ids
  instance_types = var.eks_node_instance_types
  min_size       = var.eks_node_min_size
  desired_size   = var.eks_node_desired_size
  max_size       = var.eks_node_max_size
  disk_size      = var.eks_node_disk_size
  capacity_type  = var.eks_node_capacity_type

  tags = local.all_tags
}

# S3 Bucket Module
module "s3" {
  count  = var.enable_s3 ? 1 : 0
  source = "./modules/s3"

  name_prefix = var.eks_cluster_name
  tags        = local.all_tags
}

# S3 Frontend Website Module
module "s3_website" {
  count  = var.enable_s3_website ? 1 : 0
  source = "./modules/s3-website"

  name_prefix  = var.eks_cluster_name
  frontend_dir = "${path.root}/frontend"
  tags         = local.all_tags
}

# DynamoDB Module
module "dynamodb" {
  count  = var.enable_dynamodb ? 1 : 0
  source = "./modules/dynamodb"

  table_name = var.dynamodb_table_name
  tags       = local.all_tags
}

# SQS Module
module "sqs" {
  count  = var.enable_sqs ? 1 : 0
  source = "./modules/sqs"

  name_prefix = var.eks_cluster_name
  tags        = local.all_tags
}

# Lambda Module
module "lambda" {
  count  = var.enable_lambda ? 1 : 0
  source = "./modules/lambda"

  name_prefix         = var.eks_cluster_name
  dynamodb_table_name = module.dynamodb[0].table_name
  dynamodb_table_arn  = module.dynamodb[0].table_arn
  sqs_queue_arn       = module.sqs[0].queue_arn
  timeout             = var.lambda_timeout
  memory_size         = var.lambda_memory_size
  tags                = local.all_tags

  depends_on = [module.dynamodb, module.sqs]
}

# Lambda Query Module
module "lambda_query" {
  count  = var.enable_lambda_query ? 1 : 0
  source = "./modules/lambda-query"

  name_prefix         = var.eks_cluster_name
  dynamodb_table_name = module.dynamodb[0].table_name
  dynamodb_table_arn  = module.dynamodb[0].table_arn
  dynamodb_stream_arn = module.dynamodb[0].stream_arn
  sns_topic_arn       = module.sns.topic_arn
  
  memory_size         = 2048
  timeout             = 30
  
  tags                = local.all_tags

  depends_on = [module.dynamodb]
}

# API Gateway Module
module "api_gateway" {
  count  = var.enable_api_gateway ? 1 : 0
  source = "./modules/api-gateway"

  name_prefix          = var.eks_cluster_name
  lambda_invoke_arn    = module.lambda_query[0].function_invoke_arn
  lambda_function_name = module.lambda_query[0].function_name
  tags                 = local.all_tags

  depends_on = [module.lambda_query]
}

# CloudWatch Module
module "cloudwatch" {
  count  = var.enable_cloudwatch ? 1 : 0
  source = "./modules/cloudwatch"

  name_prefix           = var.eks_cluster_name
  aws_region            = var.aws_region
  processor_lambda_name = module.lambda[0].function_name
  query_lambda_name     = module.lambda_query[0].function_name
  tags                  = local.all_tags

  depends_on = [module.lambda, module.lambda_query]
}

# Simulator Module (EventBridge + Lambda)
module "simulator" {
  count  = var.enable_simulator ? 1 : 0
  source = "./modules/simulator"

  name_prefix         = var.eks_cluster_name
  dynamodb_table_name = module.dynamodb[0].table_name
  dynamodb_table_arn  = module.dynamodb[0].table_arn
  tags                = local.all_tags

  depends_on = [module.dynamodb]
}

# Monitoring Module (Prometheus + Grafana + Alertmanager)
module "monitoring" {
  count  = var.enable_monitoring ? 1 : 0
  source = "./modules/monitoring"

  name_prefix             = var.eks_cluster_name
  cluster_name            = module.eks_cluster.cluster_name
  cluster_oidc_issuer_url = module.eks_cluster.cluster_oidc_issuer_url
  grafana_admin_password  = var.grafana_admin_password
  grafana_service_type    = var.grafana_service_type
  prometheus_retention    = var.prometheus_retention
  enable_alertmanager     = var.enable_alertmanager
  tags                    = local.all_tags

  depends_on = [module.eks_node_group]
}

# ============================================================================
# Alerts Module (Amazon SNS)
# ============================================================================

module "sns" {
  source = "./modules/sns"

  name_prefix = var.eks_cluster_name
  alert_email = var.alert_email

  tags = local.all_tags
}
