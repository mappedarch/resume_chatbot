terraform {
  required_version = ">= 1.7.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.60"
    }
  }

  # This stores your Terraform state file in S3 so it's not lost on your laptop.
  # You must create this S3 bucket + DynamoDB lock table manually first (one-time).
  backend "s3" {
    bucket         = "nitya-resume-tfstate"
    key            = "chatbot/terraform.tfstate"
    region         = "eu-central-1"
    dynamodb_table = "resume-terraform-locks"
    encrypt        = true
  }
}

provider "aws" {
  region = var.aws_region
}