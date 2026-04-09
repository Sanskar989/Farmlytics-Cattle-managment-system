resource "aws_sns_topic" "alerts" {
  name = "${var.name_prefix}-cattle-alerts"

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-cattle-alerts"
    Type = "SNS Topic"
  })
}

resource "aws_sns_topic_subscription" "email_alert" {
  count     = var.alert_email != "" ? 1 : 0
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}
