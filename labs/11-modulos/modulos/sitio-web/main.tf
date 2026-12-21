locals {
  etiquetas = merge({ curso = "terraform", sitio = var.nombre }, var.etiquetas)
}

resource "docker_image" "this" {
  name         = var.imagen
  keep_locally = true
}

resource "docker_container" "this" {
  name  = "curso-11-${var.nombre}"
  image = docker_image.this.image_id

  ports {
    internal = 80
    external = var.puerto
  }

  upload {
    file    = "/usr/share/nginx/html/index.html"
    content = templatefile("${path.module}/plantillas/index.html.tftpl", { titulo = var.titulo, nombre = var.nombre })
  }

  dynamic "labels" {
    for_each = local.etiquetas
    content {
      label = labels.key
      value = labels.value
    }
  }
}
