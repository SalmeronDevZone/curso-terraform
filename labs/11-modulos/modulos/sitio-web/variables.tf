variable "nombre" {
  description = "Nombre del sitio. Se usa en el nombre del contenedor"
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]+$", var.nombre))
    error_message = "El nombre solo admite minúsculas, números y guiones."
  }
}

variable "puerto" {
  description = "Puerto del equipo en el que se publica el sitio"
  type        = number
}

variable "titulo" {
  description = "Título que se muestra en la página"
  type        = string
}

variable "imagen" {
  description = "Imagen de nginx que se usará"
  type        = string
  default     = "nginx:1.29-alpine"
}

variable "etiquetas" {
  description = "Etiquetas adicionales para el contenedor"
  type        = map(string)
  default     = {}
}
