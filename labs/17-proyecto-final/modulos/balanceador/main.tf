# nginx como balanceador: su configuración se genera a partir de la lista de réplicas.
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
  description = "Red compartida con las réplicas"
  type        = string
}

variable "puerto" {
  description = "Puerto publicado en el host"
  type        = number

  validation {
    condition     = var.puerto >= 8080 && var.puerto <= 8199
    error_message = "El puerto debe estar entre 8080 y 8199."
  }
}

variable "servidores" {
  description = "Nombres DNS de las réplicas a las que reparte el tráfico"
  type        = list(string)

  validation {
    condition     = length(var.servidores) > 0
    error_message = "El balanceador necesita al menos un servidor."
  }
}

locals {
  configuracion = templatefile("${path.module}/plantillas/nginx.conf.tftpl", {
    servidores = var.servidores
  })
}

resource "docker_image" "nginx" {
  name         = "nginx:1.29-alpine"
  keep_locally = true
}

resource "docker_container" "lb" {
  name  = "${var.prefijo}-lb"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = var.puerto
  }

  networks_advanced {
    name = var.red
  }

  upload {
    file    = "/etc/nginx/conf.d/default.conf"
    content = local.configuracion
  }

  labels {
    label = "curso"
    value = "terraform"
  }
}

output "url" {
  description = "URL pública de la plataforma"
  value       = "http://localhost:${var.puerto}"
}

output "configuracion" {
  description = "Configuración de nginx generada"
  value       = local.configuracion
}
