# Este código tiene problemas a propósito: de formato, de sintaxis,
# de estilo y de seguridad. Las herramientas del módulo 15 los encuentran.
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

provider "aws" {
  region = "us-east-1"
  s3_use_path_style = true
  skip_credentials_validation = true
  skip_requesting_account_id = true
  skip_metadata_api_check = true
}

variable "entorno" {
  default = "dev"
}

variable "propietario" {
  type    = string
  default = "equipo-datos"
}

locals {
  nombre = "${var.entorno}"
}

resource "aws_s3_bucket" "datos" {
  bucket = "curso-15-datos-${local.nombre}"
}

resource "aws_s3_bucket_public_access_block" "datos" {
  bucket = aws_s3_bucket.dato.id

  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

resource "aws_security_group" "admin" {
  name        = "curso-15-admin"
  description = "Acceso de administracion"

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
