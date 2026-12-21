# --- Variables de entrada ----------------------------------------------------
# Cada variable documenta su tipo, su propósito y, si procede, sus reglas.

variable "proyecto" {
  description = "Nombre corto del proyecto, en minúsculas"
  type        = string
  default     = "tienda"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,20}$", var.proyecto))
    error_message = "El proyecto debe empezar por una letra y tener entre 3 y 21 caracteres: minúsculas, números o guiones."
  }
}

variable "entorno" {
  description = "Entorno de despliegue: dev, staging o prod"
  type        = string
  # Sin default: es obligatoria.

  validation {
    condition     = contains(["dev", "staging", "prod"], var.entorno)
    error_message = "El entorno debe ser dev, staging o prod."
  }
}

variable "puerto" {
  description = "Puerto de tu equipo en el que se publicará la web"
  type        = number
  default     = 8082

  validation {
    condition     = var.puerto >= 1024 && var.puerto <= 65535
    error_message = "Usa un puerto no privilegiado, entre 1024 y 65535."
  }
}

variable "imagen" {
  description = "Imagen de contenedor que se desplegará"
  type = object({
    nombre  = string
    version = optional(string, "1.29-alpine")
  })
  default = {
    nombre = "nginx"
  }
}

variable "etiquetas_extra" {
  description = "Etiquetas adicionales para el contenedor"
  type        = map(string)
  default     = {}
}

variable "token_api" {
  description = "Token secreto que la aplicación necesita (pásalo con TF_VAR_token_api)"
  type        = string
  sensitive   = true
}
