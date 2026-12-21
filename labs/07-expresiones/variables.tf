variable "titulo" {
  description = "Título del portal"
  type        = string
  default     = "Portal de servicios"
}

variable "servicios" {
  description = "Catálogo de servicios de la empresa"
  type = map(object({
    puerto      = number
    descripcion = string
    publico     = optional(bool, false)
    equipo      = optional(string, "plataforma")
  }))
  default = {
    tienda = {
      puerto      = 443
      descripcion = "Tienda online"
      publico     = true
      equipo      = "ecommerce"
    }
    api = {
      puerto      = 8443
      descripcion = "API pública para socios"
      publico     = true
    }
    pagos = {
      puerto      = 9000
      descripcion = "Pasarela de pagos interna"
      equipo      = "finanzas"
    }
    metricas = {
      puerto      = 9090
      descripcion = "Prometheus"
    }
  }
}

variable "etiquetas" {
  description = "Etiquetas que se aplicarán al contenedor"
  type        = map(string)
  default = {
    curso   = "terraform"
    modulo  = "07"
    entorno = "dev"
  }
}
