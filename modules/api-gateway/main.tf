# HTTP API Gateway
resource "aws_apigatewayv2_api" "cattle" {
  name          = "${var.name_prefix}-cattle-api"
  protocol_type = "HTTP"

  cors_configuration {
    allow_origins = var.cors_allow_origins
    allow_methods = ["GET", "POST", "PUT", "DELETE", "OPTIONS"]
    allow_headers = ["Content-Type", "Authorization"]
    max_age       = 3600
  }

  tags = merge(var.tags, {
    Name    = "${var.name_prefix}-cattle-api"
    Type    = "API Gateway"
    Purpose = "Cattle Telemetry API"
  })
}

# Lambda Integration
resource "aws_apigatewayv2_integration" "lambda" {
  api_id                 = aws_apigatewayv2_api.cattle.id
  integration_type       = "AWS_PROXY"
  integration_uri        = var.lambda_invoke_arn
  integration_method     = "POST"
  payload_format_version = "2.0"
}

# GET /cattle route
resource "aws_apigatewayv2_route" "get_cattle" {
  api_id    = aws_apigatewayv2_api.cattle.id
  route_key = "GET /cattle"
  target    = "integrations/${aws_apigatewayv2_integration.lambda.id}"
}

# GET /cattle/list route — paginated scan
resource "aws_apigatewayv2_route" "list_cattle" {
  api_id    = aws_apigatewayv2_api.cattle.id
  route_key = "GET /cattle/list"
  target    = "integrations/${aws_apigatewayv2_integration.lambda.id}"
}

# GET /cattle/stats route — aggregated statistics
resource "aws_apigatewayv2_route" "stats_cattle" {
  api_id    = aws_apigatewayv2_api.cattle.id
  route_key = "GET /cattle/stats"
  target    = "integrations/${aws_apigatewayv2_integration.lambda.id}"
}

# GET /cattle/recent-treated route — recently healed cattle
resource "aws_apigatewayv2_route" "recent_treated" {
  api_id    = aws_apigatewayv2_api.cattle.id
  route_key = "GET /cattle/recent-treated"
  target    = "integrations/${aws_apigatewayv2_integration.lambda.id}"
}

# POST /cattle route — add new cattle record
resource "aws_apigatewayv2_route" "post_cattle" {
  api_id    = aws_apigatewayv2_api.cattle.id
  route_key = "POST /cattle"
  target    = "integrations/${aws_apigatewayv2_integration.lambda.id}"
}

# DELETE /cattle route — delete cattle record
resource "aws_apigatewayv2_route" "delete_cattle" {
  api_id    = aws_apigatewayv2_api.cattle.id
  route_key = "DELETE /cattle"
  target    = "integrations/${aws_apigatewayv2_integration.lambda.id}"
}

# POST /cattle/alert route — manual alert dispatch
resource "aws_apigatewayv2_route" "put_cattle" {
  api_id    = aws_apigatewayv2_api.cattle.id
  route_key = "PUT /cattle"
  target    = "integrations/${aws_apigatewayv2_integration.lambda.id}"
}

resource "aws_apigatewayv2_route" "post_cattle_alert" {
  api_id    = aws_apigatewayv2_api.cattle.id
  route_key = "POST /cattle/alert"
  target    = "integrations/${aws_apigatewayv2_integration.lambda.id}"
}

# Default stage with auto-deploy
resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.cattle.id
  name        = "$default"
  auto_deploy = true

  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.api_gateway.arn
    format = jsonencode({
      requestId        = "$context.requestId"
      ip               = "$context.identity.sourceIp"
      requestTime      = "$context.requestTime"
      httpMethod       = "$context.httpMethod"
      routeKey         = "$context.routeKey"
      status           = "$context.status"
      protocol         = "$context.protocol"
      responseLength   = "$context.responseLength"
      integrationError = "$context.integrationErrorMessage"
    })
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-cattle-api-default-stage"
    Type = "API Gateway Stage"
  })
}

# CloudWatch Log Group for API Gateway access logs
resource "aws_cloudwatch_log_group" "api_gateway" {
  name              = "/aws/apigateway/${var.name_prefix}-cattle-api"
  retention_in_days = var.log_retention_days

  lifecycle {
    create_before_destroy = true
    ignore_changes        = [name]
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-cattle-api-logs"
    Type = "CloudWatch Log Group"
  })
}

# Permission for API Gateway to invoke Lambda
resource "aws_lambda_permission" "api_gateway" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = var.lambda_function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.cattle.execution_arn}/*/*"
}

output "route_put_cattle" {
  value = aws_apigatewayv2_route.put_cattle.id
}
