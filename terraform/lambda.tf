# 1. Tell Terraform to automatically zip the app.py file on the fly
data "archive_file" "lambda_zip" {
  type        = "zip"
  output_path = "${path.module}/build/lambda.zip"

  source {
    content  = file("${path.module}/build/app.py")
    filename = "app.py"
  }

  source {
    content  = file("${path.module}/build/system_prompt.txt")
    filename = "system_prompt.txt"
  }
}

# 2. CloudWatch log group
resource "aws_cloudwatch_log_group" "lambda_logs" {
  name              = "/aws/lambda/${var.project_name}"
  retention_in_days = 14  

  tags = {
    Project = var.project_name
  }
}

# 3. The Lambda function itself
resource "aws_lambda_function" "chatbot" {
  function_name = var.project_name
  role          = aws_iam_role.lambda_role.arn
  runtime       = "python3.12"
  handler       = "app.lambda_handler"

  # We now reference the auto-generated zip from the data block above
  filename         = data.archive_file.lambda_zip.output_path
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256

  timeout     = 30   
  memory_size = 256 

  environment {
    variables = {
      DYNAMODB_TABLE       = aws_dynamodb_table.resume_vectors.name
      CLAUDE_MODEL_ID      = "eu.anthropic.claude-haiku-4-5-20251001-v1:0"
      TITAN_EMBED_MODEL_ID = "amazon.titan-embed-text-v2:0"
      LOG_LEVEL            = "INFO"
    }
  }

  depends_on = [
    aws_iam_role_policy.lambda_policy,
    aws_cloudwatch_log_group.lambda_logs
  ]

  tags = {
    Project = var.project_name
  }
}