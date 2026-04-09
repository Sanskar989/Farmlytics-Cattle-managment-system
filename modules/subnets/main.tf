# Public Subnets
resource "aws_subnet" "public" {
  count                   = var.public_subnet_count
  vpc_id                  = var.vpc_id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = true

  ipv6_cidr_block = var.enable_ipv6 && var.vpc_ipv6_cidr_block != "" ? cidrsubnet(var.vpc_ipv6_cidr_block, 8, count.index) : null

  assign_ipv6_address_on_creation = var.enable_ipv6 && var.assign_ipv6_address_on_creation

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-public-${var.availability_zones[count.index]}"
    Type = "Public Subnet"
    Tier = "Public"
    },
    # EKS tags for public subnet auto-discovery (ALB/NLB)
    var.cluster_name != "" ? {
      "kubernetes.io/role/elb"                    = "1"
      "kubernetes.io/cluster/${var.cluster_name}" = "shared"
    } : {}
  )
}

# Private Application Subnets
resource "aws_subnet" "private_app" {
  count             = var.private_app_subnet_count
  vpc_id            = var.vpc_id
  cidr_block        = var.private_app_subnet_cidrs[count.index]
  availability_zone = var.availability_zones[count.index]

  ipv6_cidr_block = var.enable_ipv6 && var.vpc_ipv6_cidr_block != "" ? cidrsubnet(var.vpc_ipv6_cidr_block, 8, var.public_subnet_count + count.index) : null

  assign_ipv6_address_on_creation = var.enable_ipv6 && var.assign_ipv6_address_on_creation

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-private-app-${var.availability_zones[count.index]}"
    Type = "Private Subnet"
    Tier = "Application"
    },
    # EKS tags for private subnet auto-discovery (internal LB + node placement)
    var.cluster_name != "" ? {
      "kubernetes.io/role/internal-elb"           = "1"
      "kubernetes.io/cluster/${var.cluster_name}" = "shared"
    } : {}
  )
}

# Private Database Subnets
resource "aws_subnet" "private_db" {
  count             = var.private_db_subnet_count
  vpc_id            = var.vpc_id
  cidr_block        = var.private_db_subnet_cidrs[count.index]
  availability_zone = var.availability_zones[count.index]

  ipv6_cidr_block = var.enable_ipv6 && var.vpc_ipv6_cidr_block != "" ? cidrsubnet(var.vpc_ipv6_cidr_block, 8, var.public_subnet_count + var.private_app_subnet_count + count.index) : null

  assign_ipv6_address_on_creation = var.enable_ipv6 && var.assign_ipv6_address_on_creation

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-private-db-${var.availability_zones[count.index]}"
    Type = "Private Subnet"
    Tier = "Database"
  })
}
