variable "name_prefix" {
  description = "Prefix to be used on all the resources as identifier"
  type        = string
}

variable "tags" {
  description = "A map of tags to add to all resources"
  type        = map(string)
  default     = {}
}

variable "frontend_dir" {
  description = "The root dir of the frontend to upload"
  type        = string
}
