terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.41.0"
    }
  }
}

provider "aws" {
  region = var.region
}

resource "aws_s3_bucket" "s3-assets" {
  bucket        = "${var.org_name}new-${var.project_name}-${var.environment}-ci-cd"
  force_destroy = true
  tags = {
    organization = var.org_name
    project      = var.project_name
    environment  = var.environment
    owner        = "felipe"
    created_by   = "terraform"
  }
}

# Lo que el pipeline publica: un index.html dentro del bucket.
resource "aws_s3_object" "index" {
  bucket       = aws_s3_bucket.s3-assets.id
  key          = "index.html"
  content      = "<h1>Desplegado por GitHub Actions</h1>"
  content_type = "text/html"
}

output "bucket_name" {
  value       = aws_s3_bucket.s3-assets.bucket
  description = "Nombre del bucket creado por el pipeline"
}

output "object_key" {
  value       = aws_s3_object.index.key
  description = "Clave del objeto publicado por el pipeline"
}

output "object_url" {
  value       = "s3://${aws_s3_bucket.s3-assets.bucket}/${aws_s3_object.index.key}"
  description = "Ruta del objeto dentro de S3"
}
