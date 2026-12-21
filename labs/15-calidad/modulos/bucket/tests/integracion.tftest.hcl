# Pruebas de integración: crean recursos reales (en Moto) y los destruyen al acabar.
provider "aws" {
  region                      = "us-east-1"
  s3_use_path_style           = true
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
}

variables {
  nombre = "curso-15-integracion"
}

run "crea_el_bucket" {
  command = apply

  assert {
    condition     = output.id == "curso-15-integracion"
    error_message = "El bucket no tiene el nombre esperado."
  }

  assert {
    condition     = aws_s3_bucket_public_access_block.this.block_public_acls
    error_message = "El acceso público debe estar bloqueado."
  }

  assert {
    condition     = output.tiene_ciclo_de_vida
    error_message = "Debería existir la regla de expiración."
  }
}

run "desactiva_el_versionado" {
  # Reutiliza el estado del run anterior: es una actualización, no un bucket nuevo.
  command = apply

  variables {
    versionado = false
  }

  assert {
    condition     = !output.tiene_ciclo_de_vida
    error_message = "Al desactivar el versionado debe desaparecer la regla."
  }
}
