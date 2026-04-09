output "public_subnet_ids" {
  description = "List of IDs of public subnets"
  value       = aws_subnet.public[*].id
}

output "public_subnet_cidrs" {
  description = "List of CIDR blocks of public subnets"
  value       = aws_subnet.public[*].cidr_block
}

output "public_subnet_arns" {
  description = "List of ARNs of public subnets"
  value       = aws_subnet.public[*].arn
}

output "public_subnet_ipv6_cidrs" {
  description = "List of IPv6 CIDR blocks of public subnets"
  value       = aws_subnet.public[*].ipv6_cidr_block
}

output "private_app_subnet_ids" {
  description = "List of IDs of private application subnets"
  value       = aws_subnet.private_app[*].id
}

output "private_app_subnet_cidrs" {
  description = "List of CIDR blocks of private application subnets"
  value       = aws_subnet.private_app[*].cidr_block
}

output "private_app_subnet_arns" {
  description = "List of ARNs of private application subnets"
  value       = aws_subnet.private_app[*].arn
}

output "private_app_subnet_ipv6_cidrs" {
  description = "List of IPv6 CIDR blocks of private application subnets"
  value       = aws_subnet.private_app[*].ipv6_cidr_block
}

output "private_db_subnet_ids" {
  description = "List of IDs of private database subnets"
  value       = aws_subnet.private_db[*].id
}

output "private_db_subnet_cidrs" {
  description = "List of CIDR blocks of private database subnets"
  value       = aws_subnet.private_db[*].cidr_block
}

output "private_db_subnet_arns" {
  description = "List of ARNs of private database subnets"
  value       = aws_subnet.private_db[*].arn
}

output "private_db_subnet_ipv6_cidrs" {
  description = "List of IPv6 CIDR blocks of private database subnets"
  value       = aws_subnet.private_db[*].ipv6_cidr_block
}
