# Paso 0: el bucket que guardará el estado remoto.
# Esta configuración usa estado LOCAL: alguien tiene que crear el backend primero.
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"

  # Ajustes solo para el emulador Moto.
  s3_use_path_style           = true
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
}

resource "aws_s3_bucket" "estado" {
  bucket = "curso-10-tfstate"

  # En un bucket de estado real añadirías:
  #   lifecycle { prevent_destroy = true }
  # Aquí no, para poder limpiar el laboratorio con ./limpiar.sh
}

# Versionado: cada escritura del estado conserva la versión anterior.
resource "aws_s3_bucket_versioning" "estado" {
  bucket = aws_s3_bucket.estado.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Cifrado en reposo.
resource "aws_s3_bucket_server_side_encryption_configuration" "estado" {
  bucket = aws_s3_bucket.estado.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# El estado nunca debe ser público.
resource "aws_s3_bucket_public_access_block" "estado" {
  bucket = aws_s3_bucket.estado.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

output "bucket" {
  value = aws_s3_bucket.estado.bucket
}
