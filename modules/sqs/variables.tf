variable "name_prefix" {
  description = "Prefix for resource names"
  type        = string
}

variable "visibility_timeout_seconds" {
  description = "Visibility timeout for SQS queue (should be >= Lambda timeout)"
  type        = number
  default     = 60
}

variable "message_retention_seconds" {
  description = "Message retention period in seconds (default 4 days)"
  type        = number
  default     = 345600
}

variable "receive_wait_time_seconds" {
  description = "Wait time for long polling (0-20 seconds)"
  type        = number
  default     = 10
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
