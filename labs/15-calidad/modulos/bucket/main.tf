terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0"
    }
  }
}

# Excepciones aceptadas y justificadas (Trivy las omite):
# trivy:ignore:AWS-0089 Los logs de acceso se centralizan con CloudTrail a nivel de cuenta.
resource "aws_s3_bucket" "this" {
  bucket = var.nombre
}

resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = var.versionado ? "Enabled" : "Suspended"
  }
}

# trivy:ignore:AWS-0132 Basta con la clave gestionada por AWS para estos datos.
resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "this" {
  count = var.versionado && var.dias_retencion > 0 ? 1 : 0

  bucket = aws_s3_bucket.this.id

  rule {
    id     = "expirar-versiones-antiguas"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = var.dias_retencion
    }
  }

  depends_on = [aws_s3_bucket_versioning.this]
}
