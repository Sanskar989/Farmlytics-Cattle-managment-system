output "function_name" {
  description = "The name of the Lambda function"
  value       = aws_lambda_function.cattle_telemetry.function_name
}

output "function_arn" {
  description = "The ARN of the Lambda function"
  value       = aws_lambda_function.cattle_telemetry.arn
}

output "function_invoke_arn" {
  description = "The invoke ARN of the Lambda function"
  value       = aws_lambda_function.cattle_telemetry.invoke_arn
}

output "role_arn" {
  description = "The ARN of the Lambda IAM role"
  value       = aws_iam_role.lambda.arn
}

output "log_group_name" {
  description = "The name of the CloudWatch log group"
  value       = aws_cloudwatch_log_group.lambda.name
}
