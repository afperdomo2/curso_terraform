# 5. Security Group (Equivalente a Network Security Group)
resource "aws_security_group" "app_sg" {
  name        = "${var.project_name}-${var.environment}-web-sg"
  description = "Security group para acceso HTTP a la instancia EC2"
  vpc_id      = aws_vpc.main.id

  # Regla HTTP (Puerto 80)
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Salida permitida (Azure lo hace por defecto, AWS requiere código)
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = local.common_tags
}
