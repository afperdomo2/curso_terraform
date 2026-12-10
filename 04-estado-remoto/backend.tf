terraform {
  backend "s3" {
    key          = "terraform.tfstate" # Ruta y nombre del archivo de estado
    region       = ""                  # Región del bucket: se pasa con -backend-config (aquí no hay variables)
    bucket       = ""                  # Bucket de S3: también se pasa con -backend-config
    use_lockfile = true                # Esto reemplaza a dynamodb_table
    encrypt      = true                # Cifrado del estado en S3
  }
}
