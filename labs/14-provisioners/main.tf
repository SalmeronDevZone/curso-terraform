terraform {
  required_version = ">= 1.10"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 4.7"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.1"
    }
  }
}

provider "docker" {
  host = "unix:///var/run/docker.sock"
}

variable "mensaje" {
  description = "Texto que el script de configuración escribe en el servidor"
  type        = string
  default     = "Configurado por Terraform"
}

# Par de claves SSH generado por Terraform. Cómodo para un laboratorio, pero
# la clave privada queda en el estado: en un proyecto real, usa tu propia clave.
resource "tls_private_key" "ssh" {
  algorithm = "ED25519"
}

resource "docker_image" "ssh" {
  name         = "lscr.io/linuxserver/openssh-server:10.3_p1-r2-ls247"
  keep_locally = true
}

# Un "servidor" al que Terraform se conecta por SSH para configurarlo.
resource "docker_container" "servidor" {
  name  = "curso-14-servidor"
  image = docker_image.ssh.image_id

  env = [
    "USER_NAME=curso",
    "PUBLIC_KEY=${trimspace(tls_private_key.ssh.public_key_openssh)}",
  ]

  ports {
    internal = 2222
    external = 2214
  }

  labels {
    label = "curso"
    value = "terraform"
  }

  # Cómo llegar al servidor. Lo usan los provisioners file y remote-exec.
  connection {
    type        = "ssh"
    host        = "host.docker.internal"
    port        = 2214
    user        = "curso"
    private_key = tls_private_key.ssh.private_key_openssh
    timeout     = "2m"
  }

  # 1. Copia el script al servidor.
  provisioner "file" {
    source      = "${path.module}/scripts/configurar.sh"
    destination = "/config/configurar.sh"
  }

  # 2. Lo ejecuta por SSH.
  provisioner "remote-exec" {
    inline = [
      "sh /config/configurar.sh '${var.mensaje}'",
      "cat /config/estado.txt",
    ]
  }
}

# Acciones locales que no pertenecen a ningún recurso concreto.
resource "terraform_data" "registro" {
  # Se sustituye (y vuelve a ejecutar sus provisioners) si cambia el servidor
  # o el script de configuración.
  triggers_replace = [
    docker_container.servidor.id,
    filesha256("${path.module}/scripts/configurar.sh"),
  ]

  input = docker_container.servidor.name

  provisioner "local-exec" {
    command = "echo \"$(date '+%F %T')  desplegado  $SERVIDOR\" >> despliegues.log"

    environment = {
      SERVIDOR = self.output
    }
  }

  # Al destruir solo se puede usar self: el resto de objetos puede no existir ya.
  provisioner "local-exec" {
    when    = destroy
    command = "echo \"$(date '+%F %T')  retirado    $SERVIDOR\" >> despliegues.log"

    environment = {
      SERVIDOR = self.output
    }
  }
}

output "ssh" {
  description = "Cómo entrar al servidor (tras guardar la clave con el comando del laboratorio)"
  value       = "ssh -i clave.pem -p 2214 curso@host.docker.internal"
}
