output "queue_id" {
  description = "The URL of the SQS queue"
  value       = aws_sqs_queue.cattle_telemetry.id
}

output "queue_arn" {
  description = "The ARN of the SQS queue"
  value       = aws_sqs_queue.cattle_telemetry.arn
}

output "queue_name" {
  description = "The name of the SQS queue"
  value       = aws_sqs_queue.cattle_telemetry.name
}

output "queue_url" {
  description = "The URL of the SQS queue"
  value       = aws_sqs_queue.cattle_telemetry.url
}
