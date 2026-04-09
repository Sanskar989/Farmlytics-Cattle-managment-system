# S3 Bucket for Frontend Hosting
resource "aws_s3_bucket" "website" {
  bucket        = "${var.name_prefix}-dashboard-frontend"
  force_destroy = true

  tags = merge(var.tags, {
    Name    = "${var.name_prefix}-dashboard-frontend"
    Type    = "S3 Website Bucket"
    Purpose = "Cattle Command Center Frontend"
  })
}

resource "aws_s3_bucket_website_configuration" "website" {
  bucket = aws_s3_bucket.website.id
  index_document {
    suffix = "index.html"
  }
}

resource "aws_s3_bucket_public_access_block" "website" {
  bucket = aws_s3_bucket.website.id

  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

resource "aws_s3_bucket_policy" "website" {
  bucket = aws_s3_bucket.website.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "PublicReadGetObject"
        Effect    = "Allow"
        Principal = "*"
        Action    = "s3:GetObject"
        Resource  = "${aws_s3_bucket.website.arn}/*"
      },
    ]
  })
  depends_on = [aws_s3_bucket_public_access_block.website]
}

# Upload Frontend Files
resource "aws_s3_object" "index" {
  bucket       = aws_s3_bucket.website.id
  key          = "index.html"
  source       = "${var.frontend_dir}/index.html"
  content_type = "text/html"
  etag         = filemd5("${var.frontend_dir}/index.html")
}

resource "aws_s3_object" "css" {
  bucket       = aws_s3_bucket.website.id
  key          = "css/styles.css"
  source       = "${var.frontend_dir}/css/styles.css"
  content_type = "text/css"
  etag         = filemd5("${var.frontend_dir}/css/styles.css")
}

resource "aws_s3_object" "app_js" {
  bucket       = aws_s3_bucket.website.id
  key          = "js/app.js"
  source       = "${var.frontend_dir}/js/app.js"
  content_type = "application/javascript"
  etag         = filemd5("${var.frontend_dir}/js/app.js")
}

resource "aws_s3_object" "charts_js" {
  bucket       = aws_s3_bucket.website.id
  key          = "js/charts.js"
  source       = "${var.frontend_dir}/js/charts.js"
  content_type = "application/javascript"
  etag         = filemd5("${var.frontend_dir}/js/charts.js")
}
