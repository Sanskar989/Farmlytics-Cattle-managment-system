# Archive the Lambda function code
data "archive_file" "lambda_query_zip" {
  type        = "zip"
  source_file = "${path.module}/../../lambda/cattle_query/index.py"
  output_path = "${path.module}/../../lambda/cattle_query.zip"
}

# IAM Role for Query Lambda
resource "aws_iam_role" "lambda_query" {
  name = "${var.name_prefix}-cattle-query-lambda-role"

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
    Name = "${var.name_prefix}-cattle-query-lambda-role"
    Type = "IAM Role"
  })
}

# IAM Policy - DynamoDB full access + CloudWatch Logs
resource "aws_iam_role_policy" "lambda_query" {
  name = "${var.name_prefix}-cattle-query-lambda-policy"
  role = aws_iam_role.lambda_query.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "dynamodb:*"
        Resource = [
          var.dynamodb_table_arn,
          "${var.dynamodb_table_arn}/index/*",
          var.dynamodb_stream_arn
        ]
      },
      {
        Effect   = "Allow"
        Action   = [
          "dynamodb:DescribeStream",
          "dynamodb:GetRecords",
          "dynamodb:GetShardIterator",
          "dynamodb:ListStreams"
        ]
        Resource = var.dynamodb_stream_arn
      },
      {
        Effect   = "Allow"
        Action   = "sns:Publish"
        Resource = var.sns_topic_arn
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

# CloudWatch Log Group
resource "aws_cloudwatch_log_group" "lambda_query" {
  name              = "/aws/lambda/${var.name_prefix}-cattle-query"
  retention_in_days = var.log_retention_days

  # Prevent conflicts when Lambda auto-creates this log group before Terraform
  lifecycle {
    create_before_destroy = true
    ignore_changes        = [name]
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-cattle-query-logs"
    Type = "CloudWatch Log Group"
  })
}

# Lambda Function
resource "aws_lambda_function" "cattle_query" {
  function_name    = "${var.name_prefix}-cattle-query"
  role             = aws_iam_role.lambda_query.arn
  handler          = "index.lambda_handler"
  runtime          = var.runtime
  timeout          = var.timeout
  memory_size      = var.memory_size
  filename         = data.archive_file.lambda_query_zip.output_path
  source_code_hash = data.archive_file.lambda_query_zip.output_base64sha256

  environment {
    variables = {
      TABLE_NAME    = var.dynamodb_table_name
      SNS_TOPIC_ARN = var.sns_topic_arn
    }
  }

  tags = merge(var.tags, {
    Name    = "${var.name_prefix}-cattle-query"
    Type    = "Lambda Function"
    Purpose = "Cattle Telemetry Query"
  })

  depends_on = [
    aws_iam_role_policy.lambda_query,
    aws_cloudwatch_log_group.lambda_query
  ]
}


# DynamoDB Stream Event Source Mapping
resource "aws_lambda_event_source_mapping" "dynamodb_trigger" {
  event_source_arn  = var.dynamodb_stream_arn
  function_name     = aws_lambda_function.cattle_query.arn
  starting_position = "LATEST"
}
