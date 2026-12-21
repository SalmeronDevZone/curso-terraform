terraform {
  # Los argumentos write-only necesitan Terraform 1.11 o posterior.
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 4.7"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
    http = {
      source  = "hashicorp/http"
      version = "~> 3.5"
    }
  }
}

provider "aws" {
  region                      = "us-east-1"
  s3_use_path_style           = true
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
}

provider "docker" {
  host = "unix:///var/run/docker.sock"
}

# ── Un módulo probado con terraform test ───────────────────────────────
module "datos" {
  source = "../modulos/bucket"

  nombre = "curso-15-app-datos"
}

# ── Secretos que nunca tocan el estado ─────────────────────────────────
variable "token_api" {
  description = "Token de una API externa. Efímero: no se guarda ni en el plan ni en el estado."
  type        = string
  sensitive   = true
  ephemeral   = true
}

# Recurso efímero: se genera en cada ejecución y no se guarda.
ephemeral "random_password" "db" {
  length  = 24
  special = false
}

# value_wo es write-only: Terraform lo envía al proveedor, pero no lo guarda.
# Para cambiar el valor, incrementa value_wo_version.
resource "aws_ssm_parameter" "db_password" {
  name             = "/curso-15/db/password"
  type             = "SecureString"
  value_wo         = ephemeral.random_password.db.result
  value_wo_version = 1
}

resource "aws_ssm_parameter" "token_api" {
  name             = "/curso-15/api/token"
  type             = "SecureString"
  value_wo         = var.token_api
  value_wo_version = 1
}

# ── Una web y una comprobación continua ────────────────────────────────
resource "docker_image" "nginx" {
  name         = "nginx:1.29-alpine"
  keep_locally = true
}

resource "docker_container" "web" {
  name  = "curso-15-web"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = 8101
  }

  labels {
    label = "curso"
    value = "terraform"
  }
}

# Un check no bloquea: si falla, plan y apply terminan con un aviso.
check "web_responde" {
  data "http" "web" {
    url = "http://host.docker.internal:8101"
  }

  assert {
    condition     = data.http.web.status_code == 200
    error_message = "La web no responde con 200 en http://localhost:8101."
  }
}

output "bucket" {
  value = module.datos.id
}
