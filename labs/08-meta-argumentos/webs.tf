resource "docker_image" "nginx" {
  name         = "nginx:1.29-alpine"
  keep_locally = true
}

# Un contenedor por cada entrada del mapa var.webs.
resource "docker_container" "web" {
  for_each = var.webs

  name  = "curso-08-${each.key}"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = each.value.puerto
  }

  upload {
    file    = "/usr/share/nginx/html/index.html"
    content = "<h1>${each.value.titulo}</h1><p>Contenedor ${each.key}</p>"
  }

  labels {
    label = "curso"
    value = "terraform"
  }

  lifecycle {
    # Se comprueba ANTES de crear o modificar el recurso.
    precondition {
      condition     = each.value.puerto != 8080
      error_message = "El puerto 8080 lo usa la web del curso. Elige otro para '${each.key}'."
    }
  }
}
