# Empaqueta el código de src/hello en un ZIP que Terraform genera al planificar.
# El ZIP es un artefacto local: build/ está ignorado en .gitignore.
data "archive_file" "hello" {
  type        = "zip"
  source_dir  = "${path.module}/src/hello"
  output_path = "${path.module}/build/hello.zip"
  excludes    = ["__pycache__/**", "*.pyc"]
}

# Trust policy: permite que el servicio de Lambda asuma este rol.
data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "hello" {
  name               = "${local.name_prefix}-hello-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
  tags               = local.common_tags
}

# Policy administrada por AWS: permisos básicos para escribir logs en CloudWatch.
resource "aws_iam_role_policy_attachment" "hello_logs" {
  role       = aws_iam_role.hello.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_lambda_function" "hello" {
  function_name    = "${local.name_prefix}-hello"
  role             = aws_iam_role.hello.arn
  runtime          = "python3.13"
  handler          = "lambda_function.lambda_handler"
  filename         = data.archive_file.hello.output_path
  source_code_hash = data.archive_file.hello.output_base64sha256

  memory_size = 128
  timeout     = 5

  depends_on = [aws_iam_role_policy_attachment.hello_logs]

  tags = local.common_tags
}

data "archive_file" "echo" {
  type        = "zip"
  source_dir  = "${path.module}/src/echo"
  output_path = "${path.module}/build/echo.zip"
  excludes    = ["__pycache__/**", "*.pyc"]
}

resource "aws_iam_role" "echo" {
  name               = "${local.name_prefix}-echo-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
  tags               = local.common_tags
}

# Cada función tiene su propio rol: base para aplicar least privilege por función.
resource "aws_iam_role_policy_attachment" "echo_logs" {
  role       = aws_iam_role.echo.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_lambda_function" "echo" {
  function_name    = "${local.name_prefix}-echo"
  role             = aws_iam_role.echo.arn
  runtime          = "python3.13"
  handler          = "lambda_function.lambda_handler"
  filename         = data.archive_file.echo.output_path
  source_code_hash = data.archive_file.echo.output_base64sha256

  memory_size = 128
  timeout     = 5

  depends_on = [aws_iam_role_policy_attachment.echo_logs]

  tags = local.common_tags
}
