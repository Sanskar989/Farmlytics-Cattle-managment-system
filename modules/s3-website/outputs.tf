output "website_endpoint" {
  description = "The website endpoint URL of the frontend dashboard."
  value       = aws_s3_bucket_website_configuration.website.website_endpoint
}
