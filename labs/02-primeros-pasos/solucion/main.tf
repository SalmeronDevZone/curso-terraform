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

resource "random_pet" "mascota" {
  length    = 2
  separator = "-"
}

resource "random_integer" "edad" {
  min = 1
  max = 15
}

resource "local_file" "saludo" {
  filename = "${path.module}/salida/saludo.txt"
  content  = <<-EOT
    Hola, me llamo ${random_pet.mascota.id} y tengo ${random_integer.edad.result} años.
    Me ha creado Terraform.
  EOT
}

output "nombre" {
  description = "Nombre aleatorio generado"
  value       = random_pet.mascota.id
}

output "edad" {
  description = "Edad aleatoria de la mascota"
  value       = random_integer.edad.result
}
