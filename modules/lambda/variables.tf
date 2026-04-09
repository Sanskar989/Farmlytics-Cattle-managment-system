variable "name_prefix" {
  description = "Prefix for resource names"
  type        = string
}

variable "runtime" {
  description = "Lambda runtime"
  type        = string
  default     = "python3.12"
}

variable "timeout" {
  description = "Lambda timeout in seconds"
  type        = number
  default     = 30
}

variable "memory_size" {
  description = "Lambda memory size in MB"
  type        = number
  default     = 128
}

variable "batch_size" {
  description = "SQS batch size for Lambda trigger"
  type        = number
  default     = 10
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 14
}

variable "dynamodb_table_name" {
  description = "Name of the DynamoDB table to write to"
  type        = string
}

variable "dynamodb_table_arn" {
  description = "ARN of the DynamoDB table to write to"
  type        = string
}

variable "sqs_queue_arn" {
  description = "ARN of the SQS queue to read from"
  type        = string
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
