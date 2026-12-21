resource "docker_image" "nginx" {
  name         = "nginx:1.29-alpine"
  keep_locally = true
}

resource "docker_container" "portal" {
  name  = "curso-07-portal"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = 8084
  }

  # Un bloque "upload" por cada archivo del mapa local.archivos.
  dynamic "upload" {
    for_each = local.archivos
    content {
      file    = upload.key
      content = upload.value
    }
  }

  # Un bloque "labels" por cada etiqueta.
  dynamic "labels" {
    for_each = var.etiquetas
    content {
      label = labels.key
      value = labels.value
    }
  }
}
