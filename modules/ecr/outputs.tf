output "api_repository_url" {
  description = "URL of the API ECR repository"
  value       = aws_ecr_repository.api.repository_url
}

output "api_repository_arn" {
  description = "ARN of the API ECR repository"
  value       = aws_ecr_repository.api.arn
}

output "mqtt_repository_url" {
  description = "URL of the MQTT ECR repository"
  value       = aws_ecr_repository.mqtt.repository_url
}

output "mqtt_repository_arn" {
  description = "ARN of the MQTT ECR repository"
  value       = aws_ecr_repository.mqtt.arn
}

output "api_repository_name" {
  description = "Name of the API ECR repository"
  value       = aws_ecr_repository.api.name
}

output "mqtt_repository_name" {
  description = "Name of the MQTT ECR repository"
  value       = aws_ecr_repository.mqtt.name
}
