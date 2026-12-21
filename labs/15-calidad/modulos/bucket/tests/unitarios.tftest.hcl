# Pruebas unitarias: un proveedor simulado, sin llamar a ninguna API.
mock_provider "aws" {
  mock_resource "aws_s3_bucket" {
    defaults = {
      arn = "arn:aws:s3:::bucket-simulado"
    }
  }
}

variables {
  nombre = "curso-15-pruebas"
}

run "valores_por_defecto" {
  command = plan

  assert {
    condition     = aws_s3_bucket_versioning.this.versioning_configuration[0].status == "Enabled"
    error_message = "El versionado debería estar activado por defecto."
  }

  assert {
    condition     = length(aws_s3_bucket_lifecycle_configuration.this) == 1
    error_message = "Con versionado y 30 días debería crearse la regla de ciclo de vida."
  }
}

run "sin_versionado_no_hay_ciclo_de_vida" {
  command = plan

  variables {
    versionado = false
  }

  assert {
    condition     = aws_s3_bucket_versioning.this.versioning_configuration[0].status == "Suspended"
    error_message = "Con versionado = false el estado debería ser Suspended."
  }

  assert {
    condition     = length(aws_s3_bucket_lifecycle_configuration.this) == 0
    error_message = "Sin versionado no tiene sentido la regla de expiración."
  }
}

run "el_arn_sale_del_proveedor" {
  # Con apply, el proveedor simulado "crea" los recursos y rellena los
  # atributos calculados con los valores de mock_resource.
  command = apply

  assert {
    condition     = output.arn == "arn:aws:s3:::bucket-simulado"
    error_message = "El output arn debería exponer el ARN del bucket."
  }
}

run "rechaza_nombres_invalidos" {
  command = plan

  variables {
    nombre = "Nombre_Con_Mayusculas"
  }

  expect_failures = [var.nombre]
}

run "rechaza_retencion_excesiva" {
  command = plan

  variables {
    dias_retencion = 1000
  }

  expect_failures = [var.dias_retencion]
}
