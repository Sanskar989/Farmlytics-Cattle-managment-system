# Archive the simulator Lambda code
data "archive_file" "simulator_zip" {
  type        = "zip"
  source_file = "${path.module}/../../lambda/cattle_simulator/index.py"
  output_path = "${path.module}/../../lambda/cattle_simulator.zip"
}

# IAM Role
resource "aws_iam_role" "simulator" {
  name = "${var.name_prefix}-cattle-simulator-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-cattle-simulator-role"
    Type = "IAM Role"
  })
}

# IAM Policy — DynamoDB full access + CloudWatch Logs
resource "aws_iam_role_policy" "simulator" {
  name = "${var.name_prefix}-cattle-simulator-policy"
  role = aws_iam_role.simulator.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "dynamodb:*"
        Resource = [
          var.dynamodb_table_arn,
          "${var.dynamodb_table_arn}/index/*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:*:*:*"
      }
    ]
  })
}

# Lambda Function
resource "aws_lambda_function" "simulator" {
  function_name    = "${var.name_prefix}-cattle-simulator"
  role             = aws_iam_role.simulator.arn
  handler          = "index.lambda_handler"
  runtime          = "python3.12"
  filename         = data.archive_file.simulator_zip.output_path
  source_code_hash = data.archive_file.simulator_zip.output_base64sha256
  timeout          = 120
  memory_size      = 256

  environment {
    variables = {
      TABLE_NAME = var.dynamodb_table_name
    }
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-cattle-simulator"
    Type = "Lambda"
  })
}

# EventBridge Rule — every 1 minute
resource "aws_cloudwatch_event_rule" "simulator_cron" {
  name                = "${var.name_prefix}-cattle-simulator-cron"
  description         = "Triggers cattle health simulator every 1 minute"
  schedule_expression = "rate(1 minute)"

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-simulator-cron"
  })
}

# EventBridge Target
resource "aws_cloudwatch_event_target" "simulator_target" {
  rule      = aws_cloudwatch_event_rule.simulator_cron.name
  target_id = "CattleSimulatorLambda"
  arn       = aws_lambda_function.simulator.arn
}

# Lambda Permission for EventBridge
resource "aws_lambda_permission" "allow_eventbridge" {
  statement_id  = "AllowEventBridgeInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.simulator.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.simulator_cron.arn
}
