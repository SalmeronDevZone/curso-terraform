terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = ">= 4.0"
    }
  }
}

variable "entorno" {
  type = string
}

variable "puerto" {
  type = number
}

variable "replicas" {
  description = "Número de contenedores idénticos"
  type        = number
  default     = 1
}

resource "docker_image" "nginx" {
  name         = "nginx:1.29-alpine"
  keep_locally = true
}

resource "docker_container" "web" {
  count = var.replicas

  name  = "curso-12-dir-${var.entorno}-${count.index}"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = var.puerto + count.index
  }

  upload {
    file    = "/usr/share/nginx/html/index.html"
    content = "<h1>${var.entorno} · réplica ${count.index}</h1>"
  }

  labels {
    label = "curso"
    value = "terraform"
  }
}

output "urls" {
  value = [for c in docker_container.web : "http://localhost:${c.ports[0].external}"]
}
