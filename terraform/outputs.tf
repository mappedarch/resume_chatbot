output "dynamodb_table_name" {
  value = aws_dynamodb_table.resume_vectors.name
}

output "lambda_function_name" {
  value = aws_lambda_function.chatbot.function_name
}

output "lambda_function_arn" {
  value = aws_lambda_function.chatbot.arn
}

output "lambda_role_arn" {
  value = aws_iam_role.lambda_role.arn
}

output "api_gateway_url" {
  value = "${aws_apigatewayv2_api.chatbot_api.api_endpoint}/ask"
}

output "website_url" {
  value = "https://${aws_cloudfront_distribution.cdn.domain_name}"
}

output "cloudfront_distribution_id" {
  value = aws_cloudfront_distribution.cdn.id
}