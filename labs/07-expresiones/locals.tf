locals {
  # --- Expresiones for ----------------------------------------------------------
  # Filtrar un mapa: solo los servicios públicos.
  servicios_publicos = { for nombre, s in var.servicios : nombre => s if s.publico }

  # Transformar un mapa en una lista.
  puertos = [for s in var.servicios : s.puerto]

  # Agrupar: equipo => lista de servicios (los "..." agrupan valores con la misma clave).
  por_equipo = { for nombre, s in var.servicios : s.equipo => nombre... }

  # --- Condicionales y funciones ------------------------------------------------
  hay_publicos = length(local.servicios_publicos) > 0
  resumen      = local.hay_publicos ? "${length(local.servicios_publicos)} servicios públicos" : "Sin servicios públicos"

  # --- Archivos que se subirán al contenedor (se usan en un bloque dynamic) ------
  archivos = {
    "/usr/share/nginx/html/index.html" = templatefile("${path.module}/plantillas/index.html.tftpl", {
      titulo    = var.titulo
      resumen   = local.resumen
      servicios = local.servicios_publicos
    })

    "/usr/share/nginx/html/estado.json" = jsonencode({
      titulo     = var.titulo
      publicos   = keys(local.servicios_publicos)
      por_equipo = local.por_equipo
      puertos    = sort(local.puertos)
    })

    "/usr/share/nginx/html/robots.txt" = "User-agent: *\nDisallow: /estado.json\n"
  }
}
