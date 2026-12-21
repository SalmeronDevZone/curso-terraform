# Composición: une los módulos en una plataforma completa para un entorno.
terraform {
  required_version = ">= 1.10"

  required_providers {
    http = {
      source  = "hashicorp/http"
      version = ">= 3.5"
    }
  }
}

variable "entorno" {
  description = "Nombre del entorno (dev, prod…)"
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,9}$", var.entorno))
    error_message = "El entorno debe tener 2-10 caracteres: minúsculas y números, empezando por letra."
  }
}

variable "replicas" {
  description = "Réplicas de la aplicación"
  type        = number
}

variable "puerto" {
  description = "Puerto público del balanceador"
  type        = number
}

locals {
  prefijo = "curso-17-${var.entorno}"
}

module "red" {
  source = "../red"

  prefijo = local.prefijo
}

module "almacenamiento" {
  source = "../almacenamiento"

  prefijo = local.prefijo
}

module "base_datos" {
  source = "../base-datos"

  prefijo = local.prefijo
  entorno = var.entorno
  red     = module.red.backend
}

module "app" {
  source = "../app"

  prefijo  = local.prefijo
  replicas = var.replicas
  redes    = [module.red.frontend, module.red.backend]

  # La aplicación recibe su configuración por variables de entorno.
  configuracion = {
    ENTORNO        = var.entorno
    DATABASE_URL   = module.base_datos.url
    S3_BUCKET      = module.almacenamiento.bucket
    DYNAMODB_TABLE = module.almacenamiento.tabla_sesiones
    SQS_QUEUE_URL  = module.almacenamiento.cola_eventos
  }
}

module "balanceador" {
  source = "../balanceador"

  prefijo    = local.prefijo
  red        = module.red.frontend
  puerto     = var.puerto
  servidores = module.app.nombres
}

# Comprobación continua: avisa (sin bloquear) si la plataforma no responde.
check "plataforma_responde" {
  data "http" "salud" {
    url = "http://host.docker.internal:${var.puerto}/salud"
  }

  assert {
    condition     = data.http.salud.status_code == 200
    error_message = "El balanceador de ${var.entorno} no responde en el puerto ${var.puerto}."
  }
}

output "url" {
  description = "URL pública"
  value       = module.balanceador.url
}

output "replicas" {
  description = "Réplicas detrás del balanceador"
  value       = module.app.nombres
}

output "base_datos" {
  description = "Contenedor de la base de datos"
  value       = module.base_datos.contenedor
}

output "servicios_aws" {
  description = "Recursos gestionados en AWS"
  value = {
    bucket = module.almacenamiento.bucket
    tabla  = module.almacenamiento.tabla_sesiones
    cola   = module.almacenamiento.cola_eventos
  }
}
