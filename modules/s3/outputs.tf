output "bucket_id" {
  description = "The ID of the S3 bucket"
  value       = aws_s3_bucket.cattle_data.id
}

output "bucket_arn" {
  description = "The ARN of the S3 bucket"
  value       = aws_s3_bucket.cattle_data.arn
}

output "bucket_name" {
  description = "The name of the S3 bucket"
  value       = aws_s3_bucket.cattle_data.bucket
}

output "bucket_domain_name" {
  description = "The domain name of the S3 bucket"
  value       = aws_s3_bucket.cattle_data.bucket_domain_name
}
