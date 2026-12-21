# Estrategia 2: una carpeta (y un estado) por entorno, que llama al módulo común.
terraform {
  required_version = ">= 1.10"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 4.7"
    }
  }

  # En un proyecto real, cada entorno tendría su propio backend, por ejemplo:
  # backend "s3" { key = "prod/app/terraform.tfstate" }
}

provider "docker" {
  host = "unix:///var/run/docker.sock"
}

module "app" {
  source = "../../modulos/app"

  entorno  = "prod"
  puerto   = 8096
  replicas = 2
}

output "urls" {
  value = module.app.urls
}
