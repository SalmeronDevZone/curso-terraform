variable "nombre" {
  description = "Nombre del bucket (único en toda la partición de AWS)"
  type        = string
}

variable "versionado" {
  description = "Activa el versionado de objetos"
  type        = bool
  default     = true
}
