variable "nombre" {
  description = "Nombre del bucket (3-63 caracteres: minúsculas, números y guiones)"
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$", var.nombre))
    error_message = "El nombre debe tener 3-63 caracteres: minúsculas, números y guiones, sin guion al principio ni al final."
  }
}

variable "versionado" {
  description = "Activa el versionado de objetos"
  type        = bool
  default     = true
}

variable "dias_retencion" {
  description = "Días que se conservan las versiones antiguas (0 = sin límite)"
  type        = number
  default     = 30

  validation {
    condition     = var.dias_retencion >= 0 && var.dias_retencion <= 365
    error_message = "dias_retencion debe estar entre 0 y 365."
  }
}
