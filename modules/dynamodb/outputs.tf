output "table_name" {
  description = "The name of the DynamoDB table"
  value       = aws_dynamodb_table.cattle_telemetry.name
}

output "table_arn" {
  description = "The ARN of the DynamoDB table"
  value       = aws_dynamodb_table.cattle_telemetry.arn
}

output "table_id" {
  description = "The ID of the DynamoDB table"
  value       = aws_dynamodb_table.cattle_telemetry.id
}

output "stream_arn" {
  description = "The ARN of the DynamoDB Stream"
  value       = aws_dynamodb_table.cattle_telemetry.stream_arn
}
