# --- Un módulo local llamado una vez ------------------------------------------
module "blog" {
  source = "./modulos/sitio-web"

  nombre = "blog"
  puerto = 8088
  titulo = "El blog del equipo"
}

# --- El mismo módulo, varias instancias con for_each --------------------------
variable "sitios" {
  description = "Sitios adicionales: nombre => configuración"
  type = map(object({
    puerto = number
    titulo = string
  }))
  default = {
    docs   = { puerto = 8089, titulo = "Documentación" }
    estado = { puerto = 8090, titulo = "Estado del servicio" }
  }
}

module "sitios" {
  source   = "./modulos/sitio-web"
  for_each = var.sitios

  nombre    = each.key
  puerto    = each.value.puerto
  titulo    = each.value.titulo
  etiquetas = { tipo = "secundario" }
}

# --- Un módulo de AWS -----------------------------------------------------------
module "assets" {
  source = "./modulos/bucket-seguro"

  nombre = "curso-11-assets"
}

module "backups" {
  source = "./modulos/bucket-seguro"

  nombre     = "curso-11-backups"
  versionado = true
}
