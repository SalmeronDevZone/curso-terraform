terraform {
  required_version = ">= 1.10"

  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

resource "local_file" "hola" {
  filename = "${path.module}/hola.txt"
  content  = "¡Hola, Terraform! Este archivo lo ha creado tu primer apply.\n"
}

output "archivo" {
  value = local_file.hola.filename
}
