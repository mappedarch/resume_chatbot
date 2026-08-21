# Create a provider alias for us-east-1 (Required for CloudFront WAFs)
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
}

# 1. Create the WAF Web ACL (Global/CloudFront scope)
resource "aws_wafv2_web_acl" "chatbot_waf" {
  provider    = aws.us_east_1
  name        = "${var.project_name}-waf"
  description = "Rate-based rule to protect the chatbot via CloudFront"
  scope       = "CLOUDFRONT" # Must be CLOUDFRONT for CloudFront distributions

  default_action {
    allow {}
  }

  # 2. The Rate-Based Rule
  rule {
    name     = "RateLimitPerIP"
    priority = 0

    action {
      block {}
    }

    statement {
      rate_based_statement {
        limit              = 20 # Max 50 requests per 5-minute window per IP
        aggregate_key_type = "IP"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "RateLimitPerIP"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "${var.project_name}-waf-metrics"
    sampled_requests_enabled   = true
  }
}