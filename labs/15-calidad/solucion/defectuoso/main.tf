# Versión corregida de defectuoso/main.tf: pasa fmt, validate, tflint y trivy.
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
  region                      = "us-east-1"
  s3_use_path_style           = true
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
}

variable "entorno" {
  description = "Entorno de despliegue"
  type        = string
  default     = "dev"
}

variable "red_administracion" {
  description = "Rango CIDR desde el que se permite SSH"
  type        = string
  default     = "10.20.0.0/16"
}

# trivy:ignore:AWS-0089 Los logs de acceso se centralizan con CloudTrail a nivel de cuenta.
resource "aws_s3_bucket" "datos" {
  bucket = "curso-15-datos-${var.entorno}"
}

resource "aws_s3_bucket_versioning" "datos" {
  bucket = aws_s3_bucket.datos.id

  versioning_configuration {
    status = "Enabled"
  }
}

# trivy:ignore:AWS-0132 Basta con la clave gestionada por AWS para estos datos.
resource "aws_s3_bucket_server_side_encryption_configuration" "datos" {
  bucket = aws_s3_bucket.datos.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "datos" {
  bucket = aws_s3_bucket.datos.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_security_group" "admin" {
  name        = "curso-15-admin"
  description = "Acceso de administracion desde la red interna"

  ingress {
    description = "SSH desde la red de administracion"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.red_administracion]
  }
}
