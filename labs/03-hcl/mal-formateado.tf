# Este archivo es VÁLIDO, pero no sigue el estilo canónico.
# Ejecuta "terraform fmt -diff" para ver qué cambiaría y "terraform fmt" para arreglarlo.
locals {
    equipo="plataforma"
  etiquetas = {
      Equipo = "plataforma"
        CentroDeCoste="CC-1234"
    Gestionado = "terraform"
  }
     limite_cpu   =    4
}

output "etiquetas" {
value = local.etiquetas
    }
