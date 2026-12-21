# Solución del reto: null_resource migrado a terraform_data.
# Tras aplicarla, puedes quitar null de required_providers y borrar el bloque moved.

resource "terraform_data" "aviso" {
  triggers_replace = {
    servidor = docker_container.servidor.id
  }

  provisioner "local-exec" {
    command = "echo \"$(date +%T)  aviso enviado\" >> despliegues.log"
  }
}

moved {
  from = null_resource.aviso
  to   = terraform_data.aviso
}
