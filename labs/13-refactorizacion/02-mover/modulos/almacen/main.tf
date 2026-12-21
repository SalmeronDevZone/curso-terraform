# Bucket privado: lo usarás al mover recursos dentro de un módulo.
variable "nombre" {
  description = "Nombre del bucket"
  type        = string
}

resource "aws_s3_bucket" "this" {
  bucket = var.nombre
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

output "arn" {
  value = aws_s3_bucket.this.arn
}
