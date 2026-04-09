# DynamoDB Table for Cattle Telemetry
resource "aws_dynamodb_table" "cattle_telemetry" {
  name         = var.table_name
  billing_mode = var.billing_mode
  hash_key     = "cattleId"
  range_key    = "timestamp"

  attribute {
    name = "cattleId"
    type = "S"
  }

  attribute {
    name = "timestamp"
    type = "S"
  }

  attribute {
    name = "status"
    type = "S"
  }

  global_secondary_index {
    name            = "StatusTimeIndex"
    hash_key        = "status"
    range_key       = "timestamp"
    projection_type = "ALL"
  }

  stream_enabled   = true
  stream_view_type = "NEW_AND_OLD_IMAGES"

  point_in_time_recovery {
    enabled = var.enable_point_in_time_recovery
  }

  server_side_encryption {
    enabled = true
  }

  tags = merge(var.tags, {
    Name    = var.table_name
    Type    = "DynamoDB Table"
    Purpose = "Cattle Telemetry Data"
  })
}
