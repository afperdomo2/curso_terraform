# Permiso de recurso: autoriza a esta API a invocar la Lambda.
# Sin este permiso, la ruta responde 500 Internal Server Error.
resource "aws_lambda_permission" "apigw" {
  statement_id  = "AllowInvokeFromHttpApi"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.hello.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.hello.execution_arn}/*/*"
}

resource "aws_apigatewayv2_api" "hello" {
  name          = "${local.name_prefix}-hello-api"
  protocol_type = "HTTP"

  cors_configuration {
    allow_origins = ["*"] # demo: en producción, restringir al dominio real
    allow_methods = ["GET"]
    allow_headers = ["content-type"]
  }

  tags = local.common_tags
}

resource "aws_apigatewayv2_integration" "hello" {
  api_id                 = aws_apigatewayv2_api.hello.id
  integration_type       = "AWS_PROXY"
  integration_method     = "POST"
  integration_uri        = aws_lambda_function.hello.invoke_arn
  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_route" "hello" {
  api_id    = aws_apigatewayv2_api.hello.id
  route_key = "GET /hello"
  target    = "integrations/${aws_apigatewayv2_integration.hello.id}"
}

resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.hello.id
  name        = "$default"
  auto_deploy = true

  # Espera a que la ruta exista para publicar la API con sus rutas.
  depends_on = [aws_apigatewayv2_route.hello]

  tags = local.common_tags
}
