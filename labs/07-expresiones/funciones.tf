# Valores para practicar funciones en "terraform console". No crean recursos.
locals {
  red_base = "10.0.0.0/16"

  # cidrsubnet(prefijo, bits_nuevos, número): divide una red en subredes.
  subredes = [for i in range(3) : cidrsubnet(local.red_base, 8, i)]

  # Mezclar mapas: las claves de la derecha ganan.
  etiquetas_finales = merge({ gestionado = "terraform", entorno = "x" }, var.etiquetas)

  # Cadenas
  slug = lower(replace(trimspace("  Portal de Servicios  "), " ", "-"))

  # Colecciones
  todos_los_equipos = distinct([for s in var.servicios : s.equipo])
  aplanada          = flatten([["a", "b"], ["c"], []])

  # Codificación
  config_yaml = yamlencode({ servicios = keys(var.servicios) })
}

output "subredes" {
  value = local.subredes
}

output "url" {
  value = "http://localhost:${docker_container.portal.ports[0].external}"
}

output "por_equipo" {
  value = local.por_equipo
}
