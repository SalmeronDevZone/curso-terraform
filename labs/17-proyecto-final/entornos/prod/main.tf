# Entorno prod: solo valores, backend y proveedores. El código vive en los módulos.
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
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
    http = {
      source  = "hashicorp/http"
      version = "~> 3.5"
    }
  }

  # Configuración parcial: el resto está en ../backend.hcl
  backend "s3" {
    key = "prod/plataforma.tfstate"
  }
}

provider "aws" {
  region = "us-east-1"

  # Ajustes solo para el emulador Moto.
  s3_use_path_style           = true
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
}

provider "docker" {
  host = "unix:///var/run/docker.sock"
}

variable "replicas" {
  description = "Réplicas de la aplicación"
  type        = number
}

variable "puerto" {
  description = "Puerto público del balanceador"
  type        = number
}

module "plataforma" {
  source = "../../modulos/plataforma"

  entorno  = "prod"
  replicas = var.replicas
  puerto   = var.puerto
}

output "url" {
  value = module.plataforma.url
}

output "replicas" {
  value = module.plataforma.replicas
}

output "base_datos" {
  value = module.plataforma.base_datos
}

output "servicios_aws" {
  value = module.plataforma.servicios_aws
}
