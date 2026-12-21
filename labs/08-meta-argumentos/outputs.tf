output "buckets_count" {
  description = "Con count: lista indexada por posición"
  value       = aws_s3_bucket.con_count[*].bucket
}

output "buckets_for_each" {
  description = "Con for_each: mapa indexado por clave"
  value       = { for k, b in aws_s3_bucket.con_for_each : k => b.bucket }
}

output "urls" {
  value = { for nombre, c in docker_container.web : nombre => "http://localhost:${c.ports[0].external}" }
}

output "api" {
  value = docker_container.api.name
}
