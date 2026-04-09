output "function_name" {
  value = aws_lambda_function.simulator.function_name
}

output "function_arn" {
  value = aws_lambda_function.simulator.arn
}

output "event_rule_name" {
  value = aws_cloudwatch_event_rule.simulator_cron.name
}
