# Solución: carpeta con-errores

1. `locals.entorno` → `local.entorno`. El bloque se llama `locals`, pero los valores
   se referencian con `local.<nombre>`.
   Error: *Reference to undeclared resource* — Terraform interpreta `locals.entorno`
   como un recurso de tipo `locals`.

2. `local.replica` → `local.replicas`. Referencia a un local que no existe.
   Error: *Reference to undeclared local value*. Terraform suele sugerir el nombre correcto.

3. `descripcion` → `description`. Los argumentos de `output` están en inglés.
   Error: *Unsupported argument: An argument named "descripcion" is not expected here.*

Versión corregida:

```hcl
locals {
  entorno  = "dev"
  replicas = 2
}

output "entorno" {
  value = local.entorno
}

output "replicas" {
  value = local.replicas
}

output "resumen" {
  value       = "${local.entorno} con ${local.replicas} réplicas"
  description = "Resumen del despliegue"
}
```
