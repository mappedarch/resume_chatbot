# 1. S3 Bucket for the website files
resource "aws_s3_bucket" "website" {
  bucket = "${var.project_name}-frontend"
}

# 2. Block all public access (CloudFront will serve it, not S3 directly)
resource "aws_s3_bucket_public_access_block" "website_pab" {
  bucket                  = aws_s3_bucket.website.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# 3. Create a CloudFront Origin Access Control (OAC)
resource "aws_cloudfront_origin_access_control" "oac" {
  name                              = "${var.project_name}-oac"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# 4. Create the CloudFront Distribution
resource "aws_cloudfront_distribution" "cdn" {
  enabled             = true
  is_ipv6_enabled     = true
  default_root_object = "index.html"
  aliases = ["nityanandanayak.info", "www.nityanandanayak.info"]

  # ATTACH WAF TO CLOUDFRONT
  web_acl_id = aws_wafv2_web_acl.chatbot_waf.arn

  # ORIGIN 1: S3 Bucket (For frontend files)
  origin {
    domain_name              = aws_s3_bucket.website.bucket_regional_domain_name
    origin_id                = "myS3Origin"
    origin_access_control_id = aws_cloudfront_origin_access_control.oac.id
  }

  # ORIGIN 2: API Gateway HTTP API (For backend requests)
  origin {
    domain_name = replace(aws_apigatewayv2_api.chatbot_api.api_endpoint, "https://", "")
    origin_id   = "apiGatewayOrigin"

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "https-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  # DEFAULT BEHAVIOR: Serve S3 files
  default_cache_behavior {
    target_origin_id       = "myS3Origin"
    viewer_protocol_policy = "redirect-to-https"

    allowed_methods = ["GET", "HEAD"]
    cached_methods  = ["GET", "HEAD"]

    forwarded_values {
      query_string = false
      cookies {
        forward = "none"
      }
    }
  }

  # ORDERED BEHAVIOR: Route /ask requests to API Gateway
  # ORDERED BEHAVIOR: Route /ask requests to API Gateway
  ordered_cache_behavior {
    path_pattern     = "ask"
    target_origin_id = "apiGatewayOrigin"

    viewer_protocol_policy = "redirect-to-https"
    
    # CloudFront requires all 7 methods if POST is included
    allowed_methods = ["HEAD", "DELETE", "POST", "GET", "OPTIONS", "PUT", "PATCH"]
    
    # Only GET and HEAD can be cached
    cached_methods  = ["GET", "HEAD"]

    # Do not cache API responses
    min_ttl     = 0
    default_ttl = 0
    max_ttl     = 0

    forwarded_values {
      query_string = false
      headers      = ["Content-Type", "Origin"]
      cookies {
        forward = "none"
      }
    }
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    acm_certificate_arn      = "arn:aws:acm:us-east-1:281136219737:certificate/64bd09fe-49c5-472c-b249-967e8fcc8b35"
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }

  tags = {
    Project = var.project_name
  }
}

# 5. S3 Bucket Policy allowing CloudFront to read files
data "aws_iam_policy_document" "s3_policy" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["cloudfront.amazonaws.com"]
    }
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.website.arn}/*"]
    condition {
      test     = "StringEquals"
      variable = "AWS:SourceArn"
      values   = [aws_cloudfront_distribution.cdn.arn]
    }
  }
}

resource "aws_s3_bucket_policy" "website_policy" {
  bucket = aws_s3_bucket.website.id
  policy = data.aws_iam_policy_document.s3_policy.json
}