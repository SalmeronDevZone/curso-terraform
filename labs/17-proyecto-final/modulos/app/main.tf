# N réplicas idénticas de la aplicación, conectadas a las dos redes.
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
  description = "Prefijo de los nombres"
  type        = string
}

variable "replicas" {
  description = "Número de réplicas"
  type        = number

  validation {
    condition     = var.replicas >= 1 && var.replicas <= 10
    error_message = "replicas debe estar entre 1 y 10."
  }
}

variable "redes" {
  description = "Redes a las que se conecta cada réplica"
  type        = list(string)
}

variable "configuracion" {
  description = "Variables de entorno de la aplicación"
  type        = map(string)
  sensitive   = true
  default     = {}
}

resource "docker_image" "app" {
  name         = "traefik/whoami:v1.11.0"
  keep_locally = true
}

resource "docker_container" "app" {
  count = var.replicas

  name  = "${var.prefijo}-app-${count.index}"
  image = docker_image.app.image_id

  env = concat(
    ["WHOAMI_NAME=${var.prefijo}-app-${count.index}"],
    [for clave, valor in var.configuracion : "${clave}=${valor}"],
  )

  dynamic "networks_advanced" {
    for_each = var.redes
    content {
      name = networks_advanced.value
    }
  }

  labels {
    label = "curso"
    value = "terraform"
  }
}

output "nombres" {
  description = "Nombres de las réplicas (también son su nombre DNS en las redes)"
  value       = docker_container.app[*].name
}
