import {
  to = aws_s3_bucket.my_remote_bucket
  id = "afperdomocorp-curso-terraform-import" # Nombre del bucket, no el ARN
}

resource "aws_s3_bucket" "my_remote_bucket" {
  # Sin argumentos: Terraform completa el estado con lo que lee del bucket.

  lifecycle {
    prevent_destroy = true
  }
}

# Después de importar, empiezas a gestionar el bucket: aquí, el versionado.
resource "aws_s3_bucket_versioning" "versioning" {
  bucket = aws_s3_bucket.my_remote_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

output "bucket_name" {
  value       = aws_s3_bucket.my_remote_bucket.bucket
  description = "Nombre del bucket importado"
}

output "bucket_arn" {
  value       = aws_s3_bucket.my_remote_bucket.arn
  description = "ARN del bucket importado"
}

output "versioning_status" {
  value       = aws_s3_bucket_versioning.versioning.versioning_configuration[0].status
  description = "Estado del versionado del bucket importado"
}
