output "api_id" {
  description = "The ID of the API Gateway"
  value       = aws_apigatewayv2_api.cattle.id
}

output "api_endpoint" {
  description = "The endpoint URL of the API Gateway"
  value       = aws_apigatewayv2_api.cattle.api_endpoint
}

output "api_url" {
  description = "The full URL to query cattle telemetry"
  value       = "${aws_apigatewayv2_api.cattle.api_endpoint}/cattle"
}

output "api_execution_arn" {
  description = "The execution ARN of the API Gateway"
  value       = aws_apigatewayv2_api.cattle.execution_arn
}

output "stage_name" {
  description = "The name of the API Gateway stage"
  value       = aws_apigatewayv2_stage.default.name
}
