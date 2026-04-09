# SQS Queue for Cattle Telemetry
resource "aws_sqs_queue" "cattle_telemetry" {
  name                       = "${var.name_prefix}-cattle-telemetry"
  visibility_timeout_seconds = var.visibility_timeout_seconds
  message_retention_seconds  = var.message_retention_seconds
  receive_wait_time_seconds  = var.receive_wait_time_seconds

  tags = merge(var.tags, {
    Name    = "${var.name_prefix}-cattle-telemetry"
    Type    = "SQS Queue"
    Purpose = "Cattle Telemetry Messages"
  })
}
