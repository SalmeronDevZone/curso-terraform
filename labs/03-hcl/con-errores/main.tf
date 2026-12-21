# Este proyecto tiene TRES errores. Ejecuta "terraform init" y "terraform validate"
# y corrígelos uno a uno leyendo los mensajes.

locals {
  entorno  = "dev"
  replicas = 2
}

output "entorno" {
  value = locals.entorno
}

output "replicas" {
  value = local.replica
}

output "resumen" {
  value = "${local.entorno} con ${local.replicas} réplicas"
  descripcion = "Resumen del despliegue"
}
