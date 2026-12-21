resource "docker_image" "web" {
  name         = "${var.imagen.nombre}:${var.imagen.version}"
  keep_locally = true
}

resource "docker_container" "web" {
  name    = "curso-06-${local.nombre_base}"
  image   = docker_image.web.image_id
  restart = local.es_prod ? "unless-stopped" : "no"

  ports {
    internal = 80
    external = var.puerto
  }

  env = [
    "APP_ENTORNO=${var.entorno}",
    "APP_TOKEN=${var.token_api}",
  ]

  upload {
    file    = "/usr/share/nginx/html/index.html"
    content = local.pagina
  }

  labels {
    label = "curso"
    value = "terraform"
  }

  labels {
    label = "entorno"
    value = var.entorno
  }
}
