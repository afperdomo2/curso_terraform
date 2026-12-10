data "aws_ami" "amazon_linux_2023_ami" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["al2023-ami-2023*-x86_64"] # Filtro para la versión estable actual
  }
}

resource "aws_instance" "ec2_instance" {
  ami           = data.aws_ami.amazon_linux_2023_ami.id
  instance_type = "t3.micro"
  count         = 1 # Cantidad de instancias a crear

  # Asociación de red
  subnet_id                   = aws_subnet.main_subnet.id
  vpc_security_group_ids      = [aws_security_group.app_sg.id]
  associate_public_ip_address = true # Para que la instancia tenga IP pública y sea accesible desde internet

  # Disco de Sistema (OS Disk)
  root_block_device {
    volume_type = "gp3"
    volume_size = 8
  }

  key_name = var.key_name

  user_data = <<-EOF
              #!/bin/bash
              # Actualizar paquetes e instalar Apache (httpd)
              dnf update -y
              dnf install -y httpd
              systemctl start httpd
              systemctl enable httpd
              echo "<h1>Servidor Amazon Linux 2023 desplegado por Terraform</h1>" > /var/www/html/index.html
              EOF

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-${var.environment}-web-${count.index + 1}"
  })
}
