output "url_web" {
  description = "Abre esta URL en tu navegador"
  value       = "http://localhost:${docker_container.web.ports[0].external}"
}

output "buckets" {
  description = "Región de cada bucket"
  value = {
    (aws_s3_bucket.america.bucket) = aws_s3_bucket.america.region
    (aws_s3_bucket.europa.bucket)  = aws_s3_bucket.europa.region
    (aws_s3_bucket.asia.bucket)    = aws_s3_bucket.asia.region
  }
}
