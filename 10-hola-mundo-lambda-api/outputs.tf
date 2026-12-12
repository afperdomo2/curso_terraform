output "lambda_name" {
  value       = aws_lambda_function.hello.function_name
  description = "Nombre de la función Lambda desplegada"
}

output "invoke_url" {
  value       = "${trimsuffix(aws_apigatewayv2_stage.default.invoke_url, "/")}/hello"
  description = "URL pública del endpoint GET /hello"
}

output "echo_url" {
  value       = "${trimsuffix(aws_apigatewayv2_stage.default.invoke_url, "/")}/echo"
  description = "URL pública del endpoint POST /echo"
}
