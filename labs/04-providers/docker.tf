# Descarga la imagen de nginx (equivale a "docker pull").
resource "docker_image" "nginx" {
  name         = "nginx:1.29-alpine"
  keep_locally = true # al destruir, no borra la imagen de tu equipo
}

# Arranca un contenedor con nginx publicado en http://localhost:8081
resource "docker_container" "web" {
  name  = "curso-04-web"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = 8081
  }

  # Sube un index.html al contenedor antes de arrancarlo.
  upload {
    file    = "/usr/share/nginx/html/index.html"
    content = <<-HTML
      <!doctype html>
      <html lang="es">
        <body style="font-family:system-ui;display:grid;place-items:center;height:100vh;margin:0;background:#161127;color:#e6e0f5">
          <div style="text-align:center">
            <h1>Hola desde Terraform</h1>
            <p>Este contenedor lo ha creado el provider <code>kreuzwerker/docker</code>.</p>
          </div>
        </body>
      </html>
    HTML
  }

  labels {
    label = "curso"
    value = "terraform"
  }
}
