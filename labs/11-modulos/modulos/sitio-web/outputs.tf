output "url" {
  description = "URL pública del sitio"
  value       = "http://localhost:${var.puerto}"
}

output "contenedor" {
  description = "Nombre del contenedor creado"
  value       = docker_container.this.name
}
