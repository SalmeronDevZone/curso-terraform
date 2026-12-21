output "url" {
  description = "URL de la web desplegada"
  value       = "http://localhost:${var.puerto}"
}

output "contenedor" {
  description = "Nombre del contenedor Docker"
  value       = docker_container.web.name
}

output "etiquetas" {
  description = "Etiquetas calculadas (local.etiquetas)"
  value       = local.etiquetas
}

output "token" {
  description = "Ejemplo de output sensible: no se muestra en la salida normal"
  value       = var.token_api
  sensitive   = true
}
