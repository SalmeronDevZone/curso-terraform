variable "colas" {
  description = "Nombres de los buckets de colas de trabajo"
  type        = list(string)
  default     = ["pedidos", "facturas", "envios"]
}

variable "webs" {
  description = "Sitios web: nombre => configuración"
  type = map(object({
    puerto = number
    titulo = string
  }))
  default = {
    blog = { puerto = 8085, titulo = "Blog" }
    docs = { puerto = 8086, titulo = "Documentación" }
  }
}

variable "version_api" {
  description = "Versión de la API desplegada (cambia para ver create_before_destroy)"
  type        = string
  default     = "1.0"
}

variable "config_api" {
  description = "Versión de la configuración de la API (cambia para ver replace_triggered_by)"
  type        = string
  default     = "v1"
}
