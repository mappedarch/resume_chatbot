variable "aws_region" {
  description = "AWS region for all resources"
  type        = string
  default     = "eu-central-1"
}

variable "project_name" {
  description = "Used as a prefix for all resource names"
  type        = string
  default     = "nitya-resume-chatbot"
}

variable "environment" {
  description = "Deployment stage (dev / prod)"
  type        = string
  default     = "dev"
}