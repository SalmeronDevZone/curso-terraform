resource "docker_image" "busybox" {
  name         = "busybox:1.37"
  keep_locally = true
}

# --- create_before_destroy -----------------------------------------------------
# Al cambiar la versión, el nombre cambia y el contenedor se reemplaza.
# Con create_before_destroy, el nuevo se crea ANTES de borrar el antiguo.
resource "docker_container" "api" {
  name    = "curso-08-api-v${replace(var.version_api, ".", "-")}"
  image   = docker_image.busybox.image_id
  command = ["sleep", "infinity"]

  labels {
    label = "curso"
    value = "terraform"
  }

  lifecycle {
    create_before_destroy = true

    # Reemplaza el contenedor cuando cambie la configuración, aunque ningún
    # argumento propio haya cambiado.
    replace_triggered_by = [terraform_data.config_api]
  }
}

# terraform_data guarda un valor en el estado; cuando cambia, se reemplaza.
resource "terraform_data" "config_api" {
  input = var.config_api
}

# --- ignore_changes ------------------------------------------------------------
# Otro sistema ajusta el timeout de la cola: Terraform no debe revertirlo.
resource "aws_sqs_queue" "trabajos" {
  name                       = "curso-08-trabajos"
  visibility_timeout_seconds = 30

  lifecycle {
    ignore_changes = [visibility_timeout_seconds]
  }
}

# --- prevent_destroy -----------------------------------------------------------
resource "aws_s3_bucket" "critico" {
  bucket = "curso-08-datos-criticos"

  lifecycle {
    # Descomenta la línea siguiente y prueba "terraform destroy".
    # prevent_destroy = true
  }
}
