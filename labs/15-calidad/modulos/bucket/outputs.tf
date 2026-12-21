output "id" {
  description = "Nombre del bucket"
  value       = aws_s3_bucket.this.id
}

output "arn" {
  description = "ARN del bucket"
  value       = aws_s3_bucket.this.arn
}

output "tiene_ciclo_de_vida" {
  description = "Si se ha creado la regla de expiración de versiones"
  value       = length(aws_s3_bucket_lifecycle_configuration.this) > 0
}
