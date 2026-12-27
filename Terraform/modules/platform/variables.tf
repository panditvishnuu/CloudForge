variable "project_name" {
  type        = string
  description = "Project name used for IAM roles and Secrets Manager resources"
}

variable "environment" {
  type        = string
  description = "Environment name"
}

variable "cluster_name" {
  type        = string
  description = "Existing EKS cluster name"
}

variable "tags" {
  type        = map(string)
  description = "Tags applied to platform resources"
  default     = {}
}
