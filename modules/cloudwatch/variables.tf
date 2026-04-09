variable "name_prefix" {
  description = "Prefix for resource names"
  type        = string
}

variable "aws_region" {
  description = "AWS region for dashboard metrics"
  type        = string
}

variable "processor_lambda_name" {
  description = "Name of the processor Lambda function"
  type        = string
}

variable "query_lambda_name" {
  description = "Name of the query Lambda function"
  type        = string
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
