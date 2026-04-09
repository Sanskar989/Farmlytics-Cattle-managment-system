output "public_route_table_id" {
  description = "The ID of the public route table"
  value       = aws_route_table.public.id
}

output "private_app_route_table_id" {
  description = "The ID of the private application route table"
  value       = aws_route_table.private_app.id
}

output "private_db_route_table_id" {
  description = "The ID of the private database route table"
  value       = aws_route_table.private_db.id
}

output "public_route_table_association_ids" {
  description = "List of public route table association IDs"
  value       = aws_route_table_association.public[*].id
}

output "private_app_route_table_association_ids" {
  description = "List of private application route table association IDs"
  value       = aws_route_table_association.private_app[*].id
}

output "private_db_route_table_association_ids" {
  description = "List of private database route table association IDs"
  value       = aws_route_table_association.private_db[*].id
}
