data "aws_iam_policy" "read_only" {
  name = "IAMReadOnlyAccess"
}

resource "aws_iam_user" "new_user" {
  name = "${var.project_name}-${var.enviroment}-user"

  tags = {
    "project"    = var.project_name
    "class"      = "05-data"
    "created_by" = var.created_by
  }
}

resource "aws_iam_user_policy_attachment" "attach_read_only" {
  user       = aws_iam_user.new_user.name
  policy_arn = data.aws_iam_policy.read_only.arn
}

output "new_user_name" {
  value       = aws_iam_user.new_user.name
  description = "Nombre del usuario IAM creado"
}

output "new_user_arn" {
  value       = aws_iam_user.new_user.arn
  description = "ARN del usuario IAM creado"
}

output "policy_name" {
  value       = data.aws_iam_policy.read_only.name
  description = "Policy existente (administrada por AWS) adjuntada al usuario"
}
