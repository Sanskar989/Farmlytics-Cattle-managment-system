output "function_name" {
  description = "The name of the Lambda function"
  value       = aws_lambda_function.cattle_query.function_name
}

output "function_arn" {
  description = "The ARN of the Lambda function"
  value       = aws_lambda_function.cattle_query.arn
}

output "function_invoke_arn" {
  description = "The invoke ARN of the Lambda function"
  value       = aws_lambda_function.cattle_query.invoke_arn
}

output "role_arn" {
  description = "The ARN of the Lambda IAM role"
  value       = aws_iam_role.lambda_query.arn
}
