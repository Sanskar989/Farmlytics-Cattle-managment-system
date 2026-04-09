output "dashboard_name" {
  description = "The name of the CloudWatch dashboard"
  value       = aws_cloudwatch_dashboard.lambda_dashboard.dashboard_name
}

output "processor_error_alarm_arn" {
  description = "ARN of the processor Lambda error alarm"
  value       = aws_cloudwatch_metric_alarm.processor_errors.arn
}

output "query_error_alarm_arn" {
  description = "ARN of the query Lambda error alarm"
  value       = aws_cloudwatch_metric_alarm.query_errors.arn
}
