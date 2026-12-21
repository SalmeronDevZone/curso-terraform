terraform {
  required_version = ">= 1.10"

  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

# Genera un nombre aleatorio del estilo "gentle-walrus".
resource "random_pet" "mascota" {
  length    = 2
  separator = "-"
}

# Escribe un archivo que usa el nombre generado.
resource "local_file" "saludo" {
  filename = "${path.module}/salida/saludo.txt"
  content  = <<-EOT
    Hola, me llamo ${random_pet.mascota.id}.
    Me ha creado Terraform.
  EOT
}

output "nombre" {
  description = "Nombre aleatorio generado"
  value       = random_pet.mascota.id
}
