# CloudWatch Alarms for Processor Lambda (SQS → DynamoDB)
resource "aws_cloudwatch_metric_alarm" "processor_errors" {
  alarm_name          = "${var.name_prefix}-processor-lambda-errors"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = 300
  statistic           = "Sum"
  threshold           = 1
  alarm_description   = "Processor Lambda function errors"
  treat_missing_data  = "notBreaching"

  dimensions = {
    FunctionName = var.processor_lambda_name
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-processor-lambda-errors"
    Type = "CloudWatch Alarm"
  })
}

resource "aws_cloudwatch_metric_alarm" "processor_throttles" {
  alarm_name          = "${var.name_prefix}-processor-lambda-throttles"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "Throttles"
  namespace           = "AWS/Lambda"
  period              = 300
  statistic           = "Sum"
  threshold           = 1
  alarm_description   = "Processor Lambda function throttles"
  treat_missing_data  = "notBreaching"

  dimensions = {
    FunctionName = var.processor_lambda_name
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-processor-lambda-throttles"
    Type = "CloudWatch Alarm"
  })
}

# CloudWatch Alarms for Query Lambda (API Gateway → DynamoDB)
resource "aws_cloudwatch_metric_alarm" "query_errors" {
  alarm_name          = "${var.name_prefix}-query-lambda-errors"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = 300
  statistic           = "Sum"
  threshold           = 1
  alarm_description   = "Query Lambda function errors"
  treat_missing_data  = "notBreaching"

  dimensions = {
    FunctionName = var.query_lambda_name
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-query-lambda-errors"
    Type = "CloudWatch Alarm"
  })
}

resource "aws_cloudwatch_metric_alarm" "query_throttles" {
  alarm_name          = "${var.name_prefix}-query-lambda-throttles"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "Throttles"
  namespace           = "AWS/Lambda"
  period              = 300
  statistic           = "Sum"
  threshold           = 1
  alarm_description   = "Query Lambda function throttles"
  treat_missing_data  = "notBreaching"

  dimensions = {
    FunctionName = var.query_lambda_name
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-query-lambda-throttles"
    Type = "CloudWatch Alarm"
  })
}

# CloudWatch Dashboard for both Lambdas
resource "aws_cloudwatch_dashboard" "lambda_dashboard" {
  dashboard_name = "${var.name_prefix}-lambda-dashboard"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6
        properties = {
          title = "Lambda Invocations"
          metrics = [
            ["AWS/Lambda", "Invocations", "FunctionName", var.processor_lambda_name, { label = "Processor Lambda" }],
            ["AWS/Lambda", "Invocations", "FunctionName", var.query_lambda_name, { label = "Query Lambda" }]
          ]
          period = 300
          region = var.aws_region
          stat   = "Sum"
          view   = "timeSeries"
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 0
        width  = 12
        height = 6
        properties = {
          title = "Lambda Errors"
          metrics = [
            ["AWS/Lambda", "Errors", "FunctionName", var.processor_lambda_name, { label = "Processor Errors" }],
            ["AWS/Lambda", "Errors", "FunctionName", var.query_lambda_name, { label = "Query Errors" }]
          ]
          period = 300
          region = var.aws_region
          stat   = "Sum"
          view   = "timeSeries"
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6
        properties = {
          title = "Lambda Duration (ms)"
          metrics = [
            ["AWS/Lambda", "Duration", "FunctionName", var.processor_lambda_name, { label = "Processor Duration" }],
            ["AWS/Lambda", "Duration", "FunctionName", var.query_lambda_name, { label = "Query Duration" }]
          ]
          period = 300
          region = var.aws_region
          stat   = "Average"
          view   = "timeSeries"
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 6
        width  = 12
        height = 6
        properties = {
          title = "Lambda Throttles"
          metrics = [
            ["AWS/Lambda", "Throttles", "FunctionName", var.processor_lambda_name, { label = "Processor Throttles" }],
            ["AWS/Lambda", "Throttles", "FunctionName", var.query_lambda_name, { label = "Query Throttles" }]
          ]
          period = 300
          region = var.aws_region
          stat   = "Sum"
          view   = "timeSeries"
        }
      }
    ]
  })
}
