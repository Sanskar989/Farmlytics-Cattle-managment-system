variable "name_prefix" {
  description = "Prefix for all resources"
  type        = string
}

variable "alert_email" {
  description = "Email address to subscribe to SNS alerts"
  type        = string
}

variable "tags" {
  description = "Common tags for resources"
  type        = map(string)
  default     = {}
}
