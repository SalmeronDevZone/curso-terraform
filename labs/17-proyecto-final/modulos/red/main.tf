# Dos redes: la pública (balanceador ↔ app) y la interna (app ↔ base de datos).
terraform {
  required_version = ">= 1.10"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = ">= 4.0"
    }
  }
}

variable "prefijo" {
  description = "Prefijo de los nombres, p. ej. curso-17-dev"
  type        = string
}

resource "docker_network" "frontend" {
  name = "${var.prefijo}-frontend"

  labels {
    label = "curso"
    value = "terraform"
  }
}

# internal = true: sin salida a Internet ni acceso desde el host.
resource "docker_network" "backend" {
  name     = "${var.prefijo}-backend"
  internal = true

  labels {
    label = "curso"
    value = "terraform"
  }
}

output "frontend" {
  description = "Nombre de la red pública"
  value       = docker_network.frontend.name
}

output "backend" {
  description = "Nombre de la red interna"
  value       = docker_network.backend.name
}
