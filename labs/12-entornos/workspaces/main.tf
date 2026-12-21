# Estrategia 1: un solo código, un estado por workspace.
terraform {
  required_version = ">= 1.10"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 4.7"
    }
  }
}

provider "docker" {
  host = "unix:///var/run/docker.sock"
}

locals {
  # Configuración por workspace. "default" queda sin usar a propósito.
  config = {
    dev  = { puerto = 8092, color = "#161127", reinicio = "no" }
    prod = { puerto = 8093, color = "#5c1a12", reinicio = "unless-stopped" }
  }

  entorno = terraform.workspace
  # Si el workspace no está en el mapa (p. ej. "default"), el plan falla
  # con "Invalid index": es justo lo que queremos, nada de desplegar a ciegas.
  actual = local.config[local.entorno]
}

resource "docker_image" "nginx" {
  name         = "nginx:1.29-alpine"
  keep_locally = true
}

resource "docker_container" "web" {
  name    = "curso-12-ws-${local.entorno}"
  image   = docker_image.nginx.image_id
  restart = local.actual.reinicio

  ports {
    internal = 80
    external = local.actual.puerto
  }

  upload {
    file    = "/usr/share/nginx/html/index.html"
    content = "<body style='background:${local.actual.color};color:#fff;font-family:system-ui;display:grid;place-items:center;height:100vh;margin:0'><h1>Workspace: ${local.entorno}</h1></body>"
  }

  labels {
    label = "curso"
    value = "terraform"
  }
}

output "url" {
  value = "http://localhost:${local.actual.puerto}"
}
