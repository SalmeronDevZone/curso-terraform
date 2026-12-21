# Laboratorio 03 · Tipos y expresiones de HCL
# Este proyecto no crea recursos: solo calcula valores y los muestra como outputs.

locals {
  # --- Primitivos ----------------------------------------------------------
  proyecto = "tienda" # string
  replicas = 3        # number
  publico  = false    # bool
  nada     = null     # ausencia de valor

  # --- Colecciones (todos los elementos del mismo tipo) --------------------
  zonas   = ["eu-west-1a", "eu-west-1b", "eu-west-1c"] # list(string)
  puertos = toset([80, 443, 443, 8080])                # set(number): sin duplicados
  tamanos = {                                          # map(string)
    dev  = "pequeño"
    test = "mediano"
    prod = "grande"
  }

  # --- Estructurales (tipos mezclados) -------------------------------------
  servidores = [ # lista de objetos
    { nombre = "web-1", cpu = 2, ssd = true },
    { nombre = "web-2", cpu = 2, ssd = true },
    { nombre = "db-1", cpu = 8, ssd = false },
  ]
  tupla = ["web", 80, true] # tuple([string, number, bool])

  # --- Cadenas ---------------------------------------------------------------
  nombre_completo = "${local.proyecto}-${local.replicas}x"

  # Directiva "for" dentro de una cadena normal.
  lista_zonas = "%{for i, z in local.zonas}${i > 0 ? ", " : ""}${z}%{endfor}"

  informe = <<-EOT
    Proyecto: ${upper(local.proyecto)}
    Zonas: ${local.lista_zonas}
    Visibilidad: %{if local.publico}pública%{else}privada%{endif}
  EOT
}

output "primitivos" {
  value = {
    proyecto = local.proyecto
    replicas = local.replicas
    publico  = local.publico
  }
}

output "zonas" {
  value = local.zonas
}

output "puertos" {
  value = local.puertos
}

output "tamanos" {
  value = local.tamanos
}

output "servidores_con_ssd" {
  description = "Nombres de los servidores con disco SSD (expresión for, módulo 07)"
  value       = [for s in local.servidores : s.nombre if s.ssd]
}

output "nombre_completo" {
  value = local.nombre_completo
}

output "informe" {
  value = local.informe
}
