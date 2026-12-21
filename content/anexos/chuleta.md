---
title: Chuleta de comandos
summary: Los comandos, opciones, bloques y variables de entorno de Terraform que usarás a diario, en una sola página.
---

## El flujo de trabajo

```console
$ terraform init          # descarga proveedores y módulos, configura el backend
$ terraform fmt           # formatea el código
$ terraform validate      # comprueba sintaxis, tipos y referencias
$ terraform plan          # muestra qué va a cambiar
$ terraform apply         # aplica los cambios (pide confirmación)
$ terraform destroy       # destruye todo lo gestionado
```

## init

| Comando | Para qué |
|---|---|
| `terraform init` | Inicializar el directorio (repetirlo es seguro) |
| `terraform init -upgrade` | Actualizar proveedores y módulos a la última versión permitida |
| `terraform init -backend-config=backend.hcl` | Pasar la configuración parcial del backend |
| `terraform init -migrate-state` | Mover el estado al nuevo backend |
| `terraform init -reconfigure` | Configurar el backend de nuevo sin migrar el estado |
| `terraform init -backend=false` | Inicializar sin backend (para validar en CI) |

## plan, apply y destroy

| Opción | Efecto |
|---|---|
| `-out=tfplan` | Guarda el plan; después `terraform apply tfplan` lo aplica sin preguntar |
| `-var 'nombre=valor'` | Asigna una variable |
| `-var-file=prod.tfvars` | Carga un archivo de variables |
| `-target=DIRECCION` | Limita la operación a un recurso y sus dependencias (solo emergencias) |
| `-replace=DIRECCION` | Fuerza la sustitución de un recurso (sustituye a `taint`) |
| `-refresh-only` | Solo sincroniza el estado con la realidad, sin cambiar recursos |
| `-refresh=false` | No consulta la infraestructura real (más rápido, menos seguro) |
| `-destroy` | En `plan`, planifica la destrucción (`terraform plan -destroy`) |
| `-auto-approve` | No pide confirmación (solo en automatización) |
| `-detailed-exitcode` | En `plan`: sale con 0 (sin cambios), 1 (error) o 2 (cambios) |
| `-parallelism=N` | Operaciones simultáneas (10 por defecto) |
| `-lock-timeout=60s` | Espera al bloqueo del estado en lugar de fallar enseguida |
| `-input=false` | No pide valores interactivamente |
| `-generate-config-out=f.tf` | En `plan`: genera código para los bloques `import` |
| `-invoke=action.TIPO.NOMBRE` | En `apply`: ejecuta una acción manualmente |

## Estado

| Comando | Para qué |
|---|---|
| `terraform state list` | Listar los recursos del estado |
| `terraform state show DIRECCION` | Ver los atributos de un recurso |
| `terraform state mv ORIGEN DESTINO` | Renombrar o mover un recurso (mejor un bloque `moved`) |
| `terraform state rm DIRECCION` | Olvidar un recurso sin destruirlo (mejor un bloque `removed`) |
| `terraform state pull` | Descargar el estado remoto a la salida estándar |
| `terraform state push archivo` | Subir un estado (peligroso) |
| `terraform force-unlock ID` | Liberar un bloqueo huérfano |
| `terraform import DIRECCION ID` | Importar un recurso existente (mejor un bloque `import`) |

## Inspección

| Comando | Para qué |
|---|---|
| `terraform output` / `-raw NOMBRE` / `-json` | Ver los outputs |
| `terraform show` | Mostrar el estado actual en formato legible |
| `terraform show -json tfplan` | El plan en JSON, para políticas y scripts |
| `terraform console` | Probar expresiones y funciones de forma interactiva |
| `terraform graph \| dot -Tsvg > grafo.svg` | Dibujar el grafo de dependencias |
| `terraform providers` | Ver qué proveedores necesita cada módulo |
| `terraform providers lock -platform=linux_amd64 -platform=darwin_arm64` | Registrar hashes para varias plataformas |
| `terraform version` | Versión de Terraform y de los proveedores |
| `terraform query` | Buscar recursos existentes con bloques `list` (`.tfquery.hcl`) |

## Workspaces

```console
$ terraform workspace list
$ terraform workspace new dev
$ terraform workspace select -or-create prod
$ terraform workspace show
$ terraform workspace delete dev
```

## Calidad y pruebas

```console
$ terraform fmt -check -diff -recursive
$ terraform validate
$ tflint --init && tflint --recursive
$ trivy config --severity HIGH,CRITICAL --exit-code 1 .
$ terraform test
$ terraform test -filter=tests/unitarios.tftest.hcl -verbose
$ terraform-docs markdown table . > README.md
```

## Bloques de referencia rápida

```hcl
terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 6.0" }
  }
  backend "s3" {
    bucket       = "mi-estado"
    key          = "app/terraform.tfstate"
    region       = "eu-west-1"
    use_lockfile = true
  }
}

variable "entorno" {
  type        = string
  description = "Entorno de despliegue"
  default     = "dev"
  sensitive   = false
  nullable    = false
  validation {
    condition     = contains(["dev", "prod"], var.entorno)
    error_message = "Debe ser dev o prod."
  }
}

output "url" {
  value       = aws_lb.web.dns_name
  description = "URL pública"
}

locals {
  nombre = "app-${var.entorno}"
}

data "aws_ami" "base" { ... }

module "red" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.0"
}
```

## Meta-argumentos y lifecycle

```hcl
resource "aws_instance" "web" {
  count      = 3                         # o bien:
  for_each   = toset(["a", "b"])         # (no ambos)
  provider   = aws.europa
  depends_on = [aws_iam_role_policy.web]

  lifecycle {
    create_before_destroy = true
    prevent_destroy       = true
    ignore_changes        = [tags]
    replace_triggered_by  = [terraform_data.version]

    precondition {
      condition     = var.tipo != "t2.micro"
      error_message = "Usa una generación más reciente."
    }
    postcondition {
      condition     = self.public_ip != ""
      error_message = "La instancia necesita IP pública."
    }
  }
}
```

## Refactorización

```hcl
import {
  to = aws_s3_bucket.logs
  id = "empresa-logs"
}

moved {
  from = aws_s3_bucket.b1
  to   = module.almacen.aws_s3_bucket.this
}

removed {
  from = aws_s3_bucket.tmp
  lifecycle {
    destroy = false
  }
}
```

## Expresiones

| Sintaxis | Ejemplo |
|---|---|
| Interpolación | `"app-${var.entorno}"` |
| Condicional | `var.prod ? 3 : 1` |
| `for` a lista | `[for s in var.subredes : s.id]` |
| `for` a mapa | `{ for u in var.usuarios : u.nombre => u.rol }` |
| Filtro | `[for n in var.nums : n if n > 0]` |
| *Splat* | `aws_instance.web[*].id` |
| Bloque dinámico | `dynamic "ingress" { for_each = var.puertos; content { ... } }` |
| Directiva en plantilla | `%{ for x in lista ~}${x}%{ endfor ~}` |
| Referencias especiales | `path.module`, `path.root`, `terraform.workspace`, `self`, `count.index`, `each.key`, `each.value` |

## Funciones más usadas

| Tipo | Funciones |
|---|---|
| Texto | `format`, `join`, `split`, `lower`, `upper`, `replace`, `trimspace`, `substr`, `regex`, `startswith`, `endswith`, `strcontains` |
| Colecciones | `length`, `contains`, `keys`, `values`, `lookup`, `merge`, `concat`, `flatten`, `distinct`, `toset`, `tolist`, `tomap`, `zipmap`, `element`, `slice`, `range`, `sort` |
| Numéricas | `min`, `max`, `ceil`, `floor`, `abs`, `parseint` |
| Codificación | `jsonencode`, `jsondecode`, `yamlencode`, `yamldecode`, `base64encode`, `base64decode`, `urlencode` |
| Archivos | `file`, `fileexists`, `fileset`, `templatefile`, `filesha256`, `filebase64` |
| Red | `cidrsubnet`, `cidrhost`, `cidrnetmask` |
| Tipos y errores | `try`, `can`, `type`, `tostring`, `tonumber`, `nonsensitive`, `sensitive` |
| Fecha y aleatorios | `timestamp`, `formatdate`, `timeadd`, `uuid` |

## Precedencia de variables

De menor a mayor prioridad (gana la última):

1. `default` en el bloque `variable`
2. Variables de entorno `TF_VAR_nombre`
3. `terraform.tfvars` y `terraform.tfvars.json`
4. `*.auto.tfvars` y `*.auto.tfvars.json`, en orden alfabético
5. `-var` y `-var-file` en la línea de comandos, en el orden en que aparecen

## Variables de entorno

| Variable | Efecto |
|---|---|
| `TF_VAR_nombre` | Valor de la variable `nombre` |
| `TF_LOG` | Nivel de registro: `TRACE`, `DEBUG`, `INFO`, `WARN`, `ERROR`, `JSON` |
| `TF_LOG_PATH` | Archivo donde guardar los registros |
| `TF_LOG_CORE` / `TF_LOG_PROVIDER` | Nivel de registro solo del núcleo o solo de los proveedores |
| `TF_WORKSPACE` | Workspace activo, sin `workspace select` |
| `TF_CLI_ARGS` / `TF_CLI_ARGS_plan` | Opciones añadidas a todos los comandos o solo a uno |
| `TF_INPUT=0` | Equivale a `-input=false` |
| `TF_IN_AUTOMATION=1` | Ajusta los mensajes para pipelines |
| `TF_DATA_DIR` | Cambia la ubicación de `.terraform` |
| `TF_PLUGIN_CACHE_DIR` | Caché compartida de proveedores entre proyectos |

## La terminal del curso

| Comando | Para qué |
|---|---|
| `lab list` | Listar los laboratorios |
| `lab go 05` | Ir a la carpeta del laboratorio 05 |
| `lab check` | Comprobar Terraform, Docker, Moto y el acceso al Registry |
| `lab clean 05` | Borrar `.terraform` y estados locales de un laboratorio |
| `lab aws-reset` | Vaciar Moto (todos los recursos de AWS simulados) |
| `lab docker-clean` | Eliminar los contenedores del curso |
| `tf`, `tfi`, `tfp`, `tfa`, `tfd` | Alias de `terraform`, `init`, `plan`, `apply`, `destroy` |
| <kbd>Ctrl</kbd> + <kbd>b</kbd>, <kbd>%</kbd> | Dividir la terminal en dos paneles (tmux) |
