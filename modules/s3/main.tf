# S3 Bucket for Cattle Data
resource "aws_s3_bucket" "cattle_data" {
  bucket        = "${var.name_prefix}-cattle-data"
  force_destroy = var.force_destroy

  tags = merge(var.tags, {
    Name    = "${var.name_prefix}-cattle-data"
    Type    = "S3 Bucket"
    Purpose = "Cattle Telemetry Data Storage"
  })
}

# Enable versioning
resource "aws_s3_bucket_versioning" "cattle_data" {
  bucket = aws_s3_bucket.cattle_data.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Server-side encryption
resource "aws_s3_bucket_server_side_encryption_configuration" "cattle_data" {
  bucket = aws_s3_bucket.cattle_data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

# Block all public access
resource "aws_s3_bucket_public_access_block" "cattle_data" {
  bucket = aws_s3_bucket.cattle_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
