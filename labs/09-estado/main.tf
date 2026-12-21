# --- Un contenedor real -------------------------------------------------------
resource "docker_image" "nginx" {
  name         = "nginx:1.29-alpine"
  keep_locally = true
}

resource "docker_container" "web" {
  name  = "curso-09-web"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = 8087
  }

  labels {
    label = "curso"
    value = "terraform"
  }
}

# --- Un bucket con versionado en el AWS simulado -------------------------------
resource "aws_s3_bucket" "datos" {
  bucket = "curso-09-datos"
}

resource "aws_s3_bucket_versioning" "datos" {
  bucket = aws_s3_bucket.datos.id

  versioning_configuration {
    status = "Enabled"
  }
}

# --- Un secreto generado: verás que acaba en el estado -------------------------
resource "random_password" "db" {
  length  = 20
  special = false
}

output "password_db" {
  value     = random_password.db.result
  sensitive = true
}
