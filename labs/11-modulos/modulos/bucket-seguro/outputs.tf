output "id" {
  description = "Nombre (id) del bucket"
  value       = aws_s3_bucket.this.id
}

output "arn" {
  description = "ARN del bucket"
  value       = aws_s3_bucket.this.arn
}
