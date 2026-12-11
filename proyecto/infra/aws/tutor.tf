# Reutiliza proyecto/api/chatbot.js, la misma funcion que publica Vercel.
data "archive_file" "tutor" {
  type        = "zip"
  output_path = "${path.module}/build/tutor.zip"

  dynamic "source" {
    for_each = ["chatbot.js", "_cors.js", "_prompt.js", "_tutor_privacy.js", "_upstream_error.js"]
    content {
      filename = source.value
      content  = file("${path.module}/../../api/${source.value}")
    }
  }

  dynamic "source" {
    for_each = ["adapter.js", "index.js"]
    content {
      filename = source.value
      content  = file("${path.module}/lambda/${source.value}")
    }
  }
}

resource "aws_iam_role" "tutor" {
  name = "${local.name}-tutor"
  assume_role_policy = jsonencode({ Version = "2012-10-17", Statement = [{
    Effect    = "Allow"
    Action    = "sts:AssumeRole"
    Principal = { Service = "lambda.amazonaws.com" }
  }] })
}

resource "aws_iam_role_policy_attachment" "tutor_logs" {
  role       = aws_iam_role.tutor.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy" "tutor_secret" {
  name = "secret"
  role = aws_iam_role.tutor.id
  policy = jsonencode({ Version = "2012-10-17", Statement = [{
    Effect   = "Allow"
    Action   = "secretsmanager:GetSecretValue"
    Resource = aws_secretsmanager_secret.groq.arn
  }] })
}

resource "aws_cloudwatch_log_group" "tutor" {
  name              = "/aws/lambda/${local.name}-tutor"
  retention_in_days = 14
}

resource "aws_lambda_function" "tutor" {
  function_name    = "${local.name}-tutor"
  role             = aws_iam_role.tutor.arn
  runtime          = "nodejs22.x"
  handler          = "index.handler"
  filename         = data.archive_file.tutor.output_path
  source_code_hash = data.archive_file.tutor.output_base64sha256
  timeout          = 25
  memory_size      = 256
  environment {
    variables = {
      GROQ_SECRET_ARN = aws_secretsmanager_secret.groq.arn
      PUBLIC_ORIGIN   = "https://${var.web_domain}"
    }
  }
  depends_on = [aws_cloudwatch_log_group.tutor]
}

resource "aws_apigatewayv2_api" "tutor" {
  name          = "${local.name}-tutor"
  protocol_type = "HTTP"
}

resource "aws_apigatewayv2_integration" "tutor" {
  api_id                 = aws_apigatewayv2_api.tutor.id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.tutor.invoke_arn
  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_route" "tutor" {
  api_id    = aws_apigatewayv2_api.tutor.id
  route_key = "ANY /api/chatbot"
  target    = "integrations/${aws_apigatewayv2_integration.tutor.id}"
}

resource "aws_apigatewayv2_stage" "tutor" {
  api_id      = aws_apigatewayv2_api.tutor.id
  name        = "$default"
  auto_deploy = true
  default_route_settings {
    throttling_rate_limit  = 5
    throttling_burst_limit = 10
  }
}

resource "aws_lambda_permission" "tutor" {
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.tutor.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.tutor.execution_arn}/*"
}
