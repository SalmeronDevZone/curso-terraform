# Solución del reto: caché Redis en la red interna.
# Cópialo a modulos/cache/main.tf y llama al módulo desde modulos/plataforma.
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

variable "red" {
  description = "Red interna a la que se conecta la caché"
  type        = string
}

resource "docker_image" "redis" {
  name         = "redis:8-alpine"
  keep_locally = true
}

resource "docker_container" "cache" {
  name  = "${var.prefijo}-cache"
  image = docker_image.redis.image_id

  # Como caché: memoria limitada y expulsión de las claves menos usadas.
  command = ["redis-server", "--maxmemory", "64mb", "--maxmemory-policy", "allkeys-lru"]

  networks_advanced {
    name    = var.red
    aliases = ["cache"]
  }

  healthcheck {
    test     = ["CMD", "redis-cli", "ping"]
    interval = "2s"
    timeout  = "3s"
    retries  = 10
  }

  wait         = true
  wait_timeout = 60

  labels {
    label = "curso"
    value = "terraform"
  }
}

output "url" {
  description = "URL de conexión a la caché"
  value       = "redis://cache:6379"
}
