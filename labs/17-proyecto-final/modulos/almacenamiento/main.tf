# Servicios gestionados de AWS (en Moto): archivos, sesiones y eventos.
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0"
    }
  }
}

variable "prefijo" {
  description = "Prefijo de los nombres"
  type        = string
}

# ── Archivos de la aplicación ──────────────────────────────────────────
# trivy:ignore:AWS-0089 Los logs de acceso se centralizan a nivel de cuenta.
# trivy:ignore:AWS-0090 Los archivos se regeneran desde el código: sin versionado.
resource "aws_s3_bucket" "archivos" {
  bucket = "${var.prefijo}-archivos"
}

# trivy:ignore:AWS-0132 Basta con la clave gestionada por AWS.
resource "aws_s3_bucket_server_side_encryption_configuration" "archivos" {
  bucket = aws_s3_bucket.archivos.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "archivos" {
  bucket = aws_s3_bucket.archivos.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# ── Sesiones de usuario ────────────────────────────────────────────────
# trivy:ignore:AWS-0024 Las sesiones son efímeras: no necesitan copias puntuales.
# trivy:ignore:AWS-0025 Basta con la clave gestionada por AWS.
resource "aws_dynamodb_table" "sesiones" {
  name         = "${var.prefijo}-sesiones"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }
}

# ── Cola de eventos con cola de mensajes fallidos ──────────────────────
resource "aws_sqs_queue" "fallidos" {
  name                      = "${var.prefijo}-eventos-fallidos"
  message_retention_seconds = 1209600 # 14 días para investigar
  sqs_managed_sse_enabled   = true
}

resource "aws_sqs_queue" "eventos" {
  name                       = "${var.prefijo}-eventos"
  visibility_timeout_seconds = 30
  sqs_managed_sse_enabled    = true

  # La política de reenvío la gestiona aws_sqs_queue_redrive_policy (abajo):
  # la cola no debe intentar gestionarla también.
  lifecycle {
    ignore_changes = [redrive_policy]
  }
}

# Tras 5 intentos fallidos, el mensaje pasa a la cola de fallidos.
resource "aws_sqs_queue_redrive_policy" "eventos" {
  queue_url = aws_sqs_queue.eventos.id

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.fallidos.arn
    maxReceiveCount     = 5
  })
}

output "bucket" {
  description = "Bucket de archivos"
  value       = aws_s3_bucket.archivos.bucket
}

output "tabla_sesiones" {
  description = "Tabla de sesiones"
  value       = aws_dynamodb_table.sesiones.name
}

output "cola_eventos" {
  description = "URL de la cola de eventos"
  value       = aws_sqs_queue.eventos.url
}
