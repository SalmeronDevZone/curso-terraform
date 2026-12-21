# PostgreSQL con volumen persistente, esquema inicial y healthcheck.
terraform {
  required_version = ">= 1.10"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = ">= 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.7"
    }
  }
}

variable "prefijo" {
  description = "Prefijo de los nombres"
  type        = string
}

variable "entorno" {
  description = "Nombre del entorno (se guarda en la tabla de configuración)"
  type        = string
}

variable "red" {
  description = "Red interna a la que se conecta la base de datos"
  type        = string
}

variable "nombre_bd" {
  description = "Nombre de la base de datos"
  type        = string
  default     = "plataforma"
}

variable "usuario" {
  description = "Usuario propietario de la base de datos"
  type        = string
  default     = "app"
}

# La contraseña queda en el estado (sensible): por eso el estado vive en un
# backend cifrado y con acceso restringido.
resource "random_password" "bd" {
  length  = 24
  special = false
}

resource "docker_image" "postgres" {
  name         = "postgres:17-alpine"
  keep_locally = true
}

# El volumen sobrevive a la sustitución del contenedor: los datos no se pierden.
resource "docker_volume" "datos" {
  name = "${var.prefijo}-pgdata"

  labels {
    label = "curso"
    value = "terraform"
  }
}

resource "docker_container" "bd" {
  name  = "${var.prefijo}-db"
  image = docker_image.postgres.image_id

  env = [
    "POSTGRES_DB=${var.nombre_bd}",
    "POSTGRES_USER=${var.usuario}",
    "POSTGRES_PASSWORD=${random_password.bd.result}",
  ]

  networks_advanced {
    name    = var.red
    aliases = ["db"]
  }

  volumes {
    volume_name    = docker_volume.datos.name
    container_path = "/var/lib/postgresql/data"
  }

  # Script que PostgreSQL ejecuta la primera vez que arranca con el volumen vacío.
  upload {
    file    = "/docker-entrypoint-initdb.d/01-esquema.sql"
    content = templatefile("${path.module}/esquema.sql.tftpl", { entorno = var.entorno })
  }

  healthcheck {
    test     = ["CMD-SHELL", "pg_isready -U ${var.usuario} -d ${var.nombre_bd}"]
    interval = "2s"
    timeout  = "3s"
    retries  = 20
  }

  # Terraform espera a que el healthcheck pase antes de dar el recurso por creado.
  wait         = true
  wait_timeout = 90

  labels {
    label = "curso"
    value = "terraform"
  }
}

output "contenedor" {
  description = "Nombre del contenedor de la base de datos"
  value       = docker_container.bd.name
}

output "url" {
  description = "Cadena de conexión para la aplicación"
  value       = "postgres://${var.usuario}:${random_password.bd.result}@db:5432/${var.nombre_bd}"
  sensitive   = true
}
