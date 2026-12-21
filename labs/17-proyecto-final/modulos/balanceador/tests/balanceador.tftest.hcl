# Pruebas unitarias del balanceador con un proveedor de Docker simulado.
mock_provider "docker" {}

variables {
  prefijo    = "prueba"
  red        = "red-prueba"
  puerto     = 8150
  servidores = ["app-0", "app-1", "app-2"]
}

run "un_server_por_replica" {
  command = plan

  assert {
    condition     = length(regexall("server app-[0-9]+:80;", output.configuracion)) == 3
    error_message = "La configuración debe tener una línea server por réplica."
  }

  assert {
    condition     = strcontains(output.configuracion, "location = /salud")
    error_message = "Falta el endpoint de salud."
  }
}

run "publica_el_puerto_indicado" {
  command = plan

  assert {
    condition     = docker_container.lb.ports[0].external == 8150
    error_message = "El contenedor debe publicar el puerto de la variable."
  }

  assert {
    condition     = output.url == "http://localhost:8150"
    error_message = "La URL no coincide con el puerto."
  }
}

run "rechaza_lista_vacia" {
  command = plan

  variables {
    servidores = []
  }

  expect_failures = [var.servidores]
}

run "rechaza_puertos_fuera_de_rango" {
  command = plan

  variables {
    puerto = 80
  }

  expect_failures = [var.puerto]
}
