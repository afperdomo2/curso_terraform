# API HTTP compartida por todas las funciones de la clase.
resource "aws_apigatewayv2_api" "main" {
  name          = "${local.name_prefix}-api"
  protocol_type = "HTTP"

  cors_configuration {
    allow_origins = ["*"] # demo: en producción, restringir al dominio real
    allow_methods = ["GET", "POST"]
    allow_headers = ["content-type"]
  }

  tags = local.common_tags
}

# --- Función hello: GET /hello ---

# Permiso de recurso: autoriza a esta API a invocar la Lambda hello.
# Sin este permiso, la ruta responde 500 Internal Server Error.
resource "aws_lambda_permission" "hello_apigw" {
  statement_id  = "AllowInvokeFromHttpApi"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.hello.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.main.execution_arn}/*/*"
}

resource "aws_apigatewayv2_integration" "hello" {
  api_id                 = aws_apigatewayv2_api.main.id
  integration_type       = "AWS_PROXY"
  integration_method     = "POST"
  integration_uri        = aws_lambda_function.hello.invoke_arn
  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_route" "hello" {
  api_id    = aws_apigatewayv2_api.main.id
  route_key = "GET /hello"
  target    = "integrations/${aws_apigatewayv2_integration.hello.id}"
}

# --- Función echo: POST /echo ---

resource "aws_lambda_permission" "echo_apigw" {
  statement_id  = "AllowInvokeEchoFromHttpApi"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.echo.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.main.execution_arn}/*/*"
}

resource "aws_apigatewayv2_integration" "echo" {
  api_id                 = aws_apigatewayv2_api.main.id
  integration_type       = "AWS_PROXY"
  integration_method     = "POST"
  integration_uri        = aws_lambda_function.echo.invoke_arn
  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_route" "echo" {
  api_id    = aws_apigatewayv2_api.main.id
  route_key = "POST /echo"
  target    = "integrations/${aws_apigatewayv2_integration.echo.id}"
}

# --- Stage compartido ---
resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.main.id
  name        = "$default"
  auto_deploy = true

  # Espera a que las rutas existan para publicar la API con todas ellas.
  depends_on = [aws_apigatewayv2_route.hello, aws_apigatewayv2_route.echo]

  tags = local.common_tags
}
