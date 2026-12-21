terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 4.7"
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

# ── Paso 1 ─────────────────────────────────────────────────────────────
# Importar el bucket: escribes el recurso a mano y lo enlazas con un bloque import.
import {
  to = aws_s3_bucket.legado
  id = "curso-13-legado"
}

resource "aws_s3_bucket" "legado" {
  bucket = "curso-13-legado"
}

# ── Paso 2 ─────────────────────────────────────────────────────────────
# Importar la tabla sin escribir su código: descomenta el bloque y ejecuta
#   terraform plan -generate-config-out=generado.tf
#
# import {
#   to = aws_dynamodb_table.sesiones
#   id = "curso-13-sesiones"
# }

# ── Paso 3 ─────────────────────────────────────────────────────────────
# La red Docker: descomenta el recurso e impórtalo con el comando
#   terraform import docker_network.legado <ID de la red>
#
# resource "docker_network" "legado" {
#   name = "curso-13-red"
#
#   labels {
#     label = "curso"
#     value = "terraform"
#   }
# }
