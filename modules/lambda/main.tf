# Archive the Lambda function code
data "archive_file" "lambda_zip" {
  type        = "zip"
  source_file = "${path.module}/../../lambda/cattle_telemetry/index.py"
  output_path = "${path.module}/../../lambda/cattle_telemetry.zip"
}

# IAM Role for Lambda Function
resource "aws_iam_role" "lambda" {
  name = "${var.name_prefix}-cattle-telemetry-lambda-role"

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
    Name = "${var.name_prefix}-cattle-telemetry-lambda-role"
    Type = "IAM Role"
  })
}

# IAM Policy for Lambda - DynamoDB + SQS + CloudWatch Logs
resource "aws_iam_role_policy" "lambda" {
  name = "${var.name_prefix}-cattle-telemetry-lambda-policy"
  role = aws_iam_role.lambda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "dynamodb:*"
        Resource = var.dynamodb_table_arn
      },
      {
        Effect   = "Allow"
        Action   = "sqs:*"
        Resource = var.sqs_queue_arn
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

# CloudWatch Log Group for Lambda
resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${var.name_prefix}-cattle-telemetry"
  retention_in_days = var.log_retention_days

  lifecycle {
    create_before_destroy = true
    ignore_changes        = [name]
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-cattle-telemetry-logs"
    Type = "CloudWatch Log Group"
  })
}

# Lambda Function
resource "aws_lambda_function" "cattle_telemetry" {
  function_name    = "${var.name_prefix}-cattle-telemetry"
  role             = aws_iam_role.lambda.arn
  handler          = "index.lambda_handler"
  runtime          = var.runtime
  timeout          = var.timeout
  memory_size      = var.memory_size
  filename         = data.archive_file.lambda_zip.output_path
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256

  environment {
    variables = {
      DYNAMODB_TABLE = var.dynamodb_table_name
    }
  }

  tags = merge(var.tags, {
    Name    = "${var.name_prefix}-cattle-telemetry"
    Type    = "Lambda Function"
    Purpose = "Cattle Telemetry Processor"
  })

  depends_on = [
    aws_iam_role_policy.lambda,
    aws_cloudwatch_log_group.lambda
  ]
}

# SQS Event Source Mapping - triggers Lambda from SQS
resource "aws_lambda_event_source_mapping" "sqs_trigger" {
  event_source_arn = var.sqs_queue_arn
  function_name    = aws_lambda_function.cattle_telemetry.arn
  batch_size       = var.batch_size
  enabled          = true
}
