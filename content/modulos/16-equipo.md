---
title: Trabajo en equipo y CI/CD
short: Equipo y CI/CD
stage: profesional
duration: 60
lab: 16-equipo
summary: Llevar Terraform a un equipo con Git, revisión de planes, pipelines automáticos, políticas como código y detección de deriva, y depurar cuando algo falla.
objectives:
  - Organizar un repositorio de Terraform y su flujo de trabajo con pull requests
  - Construir un pipeline que valide, planifique y aplique con aprobación
  - Revisar planes y aplicar políticas sobre su representación JSON
  - Detectar la deriva y depurar Terraform con TF_LOG
  - Conocer HCP Terraform, Atlantis y otras plataformas de automatización
---

Cuando una sola persona aplica desde su portátil, el proceso es simple y frágil. Cuando un equipo comparte infraestructura, nadie debería ejecutar `terraform apply` a mano contra producción. Los cambios pasan por **Git**, el plan se **revisa** como se revisa el código, y un **pipeline** aplica exactamente lo que se aprobó. Este módulo junta todas las piezas del curso en ese flujo.

## El repositorio

| Se versiona | No se versiona |
|---|---|
| Archivos `.tf` y módulos | `.terraform/` (lo regenera `init`) |
| `.terraform.lock.hcl` | `terraform.tfstate` y sus copias |
| `.tfvars` sin secretos | Planes guardados (`tfplan`): pueden contener secretos |
| Configuración de herramientas (`.tflint.hcl`, `.trivyignore`) | `.terraformrc` (puede contener tokens) |

El laboratorio incluye un `.gitignore` de ejemplo listo para copiar. Además, conviene proteger la rama principal (nadie hace *push* directo) y usar un archivo `CODEOWNERS` para que los cambios en `entornos/prod/` requieran la aprobación de las personas responsables.

::: warning El lock file y las plataformas
`.terraform.lock.hcl` guarda los *hashes* de los proveedores para las plataformas en las que se ha ejecutado `init`. Si el equipo trabaja con macOS ARM y el CI corre en Linux x86, el CI puede fallar al verificar los hashes. Regístralos todos de una vez:

```console
$ terraform providers lock -platform=linux_amd64 -platform=darwin_arm64 -platform=windows_amd64
```
:::

## El flujo de trabajo

```mermaid
flowchart LR
  A["Rama y cambio"] --> B["Pull request"]
  B --> C["CI: fmt, validate, lint, seguridad, plan"]
  C --> D["Revisión del código y del plan"]
  D -->|"aprobado"| E["Merge a main"]
  E --> F["Apply con aprobación"]
  D -->|"cambios"| A
```

1. Cada cambio empieza en una **rama**.
2. Al abrir el **pull request**, el pipeline ejecuta las comprobaciones del módulo anterior y genera el **plan**, que se publica como comentario.
3. Las revisoras leen el código **y el plan**. El código dice lo que se quería hacer; el plan dice lo que va a pasar de verdad.
4. Tras el *merge*, el pipeline **aplica**, normalmente tras una aprobación manual para producción.

### Revisar un plan

Un plan se lee buscando primero lo peligroso:

- **Destrucciones** (`-`) y **sustituciones** (`-/+`, `+/-`). Una sustitución también destruye. Busca `# forces replacement` para saber qué argumento la provoca.
- **El resumen**: `Plan: 1 to add, 0 to change, 1 to destroy.` ¿Cuadra con lo que dice el *pull request*?
- **Cambios que nadie ha pedido.** Si aparecen recursos que el cambio no debería tocar, hay deriva o un error.
- **Valores `(sensitive value)` y `(known after apply)`.** No los puedes revisar, pero sí comprobar que tiene sentido que cambien.

### Aplicar exactamente lo revisado

`terraform plan -out=tfplan` guarda el plan en un archivo, y `terraform apply tfplan` aplica **ese** plan sin volver a calcularlo ni pedir confirmación. Si el estado ha cambiado desde que se generó, Terraform se niega:

```text
Error: Saved plan is stale

The given plan file can no longer be applied because the state was changed by
another operation after the plan was created.
```

Esta protección evita aplicar un plan que ya no refleja la realidad. El archivo de plan contiene valores en claro (incluidos los sensibles), así que trátalo como un secreto: no lo subas a Git y, si lo guardas como artefacto del CI, que caduque pronto.

## El pipeline

Un pipeline de Terraform tiene siempre la misma forma, sea cual sea el sistema (GitHub Actions, GitLab CI, Azure Pipelines, Jenkins…):

| Etapa | Comando | En el PR | En main |
|---|---|---|---|
| Formato | `terraform fmt -check -recursive` | ✓ | |
| Inicialización | `terraform init -input=false` | ✓ | ✓ |
| Validación | `terraform validate` | ✓ | |
| Lint y seguridad | `tflint`, `trivy config` | ✓ | |
| Pruebas | `terraform test` | ✓ | |
| Plan | `terraform plan -out=tfplan` | ✓ | ✓ |
| Políticas | sobre `terraform show -json tfplan` | ✓ | ✓ |
| Apply | `terraform apply tfplan` | | ✓ con aprobación |

Algunos detalles que marcan la diferencia:

- **`-input=false`**: en un pipeline nadie puede responder a una pregunta. Si falta una variable, mejor un error inmediato que un trabajo colgado.
- **`TF_IN_AUTOMATION=1`**: ajusta los mensajes de Terraform para que no sugieran comandos interactivos.
- **Credenciales temporales**: nada de claves de acceso fijas guardadas como secretos del CI. Con **OIDC**, el pipeline obtiene credenciales temporales de AWS, Azure o Google Cloud para cada ejecución.
- **Dos identidades**: el plan de un PR usa un rol de solo lectura; el apply, uno con permisos de escritura y disponible solo desde la rama principal.
- **Una ejecución a la vez** por estado: el bloqueo del backend lo garantiza, pero además conviene serializar los trabajos (`concurrency` en GitHub Actions) para que no fallen por el bloqueo.

El laboratorio incluye un workflow completo de GitHub Actions como ejemplo, y un `pipeline.sh` que ejecuta las mismas etapas en la terminal del curso.

## Políticas como código

Las revisiones humanas se cansan; las políticas no. Una **política** es una regla de la organización que se comprueba automáticamente sobre el plan: «ningún bucket público», «nada se destruye en producción sin autorización», «todos los recursos llevan etiqueta de coste», «solo estas regiones».

Se evalúan sobre la representación **JSON** del plan:

```console
$ terraform show -json tfplan > plan.json
$ jq '.resource_changes[] | {address, actions: .change.actions}' plan.json
{
  "address": "docker_container.web",
  "actions": ["delete", "create"]
}
```

Lo más útil del JSON:

- `resource_changes`: cada recurso con sus `actions` (`create`, `update`, `delete`, `read`, `no-op`) y los valores `before` y `after`.
- `planned_values`: cómo quedará todo tras aplicar.
- `configuration`: la configuración tal como se escribió, incluidas las expresiones.

En el laboratorio, las políticas son un script con `jq`, suficiente para entender la idea. En producción se usan herramientas específicas:

- **OPA** (*Open Policy Agent*) con **Conftest**: políticas en el lenguaje Rego, de código abierto y aplicables en cualquier CI.
- **Sentinel**: el lenguaje de políticas de HashiCorp, integrado en HCP Terraform. HCP Terraform también admite políticas OPA.
- Herramientas como **Checkov** o **Trivy** también aceptan reglas propias.

## Detectar la deriva

La **deriva** (*drift*) aparece cuando alguien cambia la infraestructura fuera de Terraform. Para detectarla, basta con planificar periódicamente con `-detailed-exitcode`:

| Código de salida | Significado |
|---|---|
| `0` | Sin cambios: la infraestructura coincide con el código |
| `1` | Error |
| `2` | Hay cambios pendientes: deriva o código sin aplicar |

Un trabajo programado (cada noche, por ejemplo) que ejecute `terraform plan -detailed-exitcode` y avise si devuelve `2` es la forma más simple de vigilar la deriva. HCP Terraform lo ofrece integrado.

## Plataformas de automatización

Montar un buen pipeline lleva trabajo: estado, bloqueos, credenciales, aprobaciones, políticas, auditoría. Varias plataformas lo resuelven por ti:

- **HCP Terraform** (antes Terraform Cloud) y su versión autoalojada, **Terraform Enterprise**: ejecución remota, workspaces con estado y variables, integración con GitHub/GitLab (*VCS-driven workflow*: un plan especulativo por PR y apply tras el *merge*), registro privado de módulos, políticas Sentinel y OPA, detección de deriva, estimación de costes y *run tasks* para integrar herramientas externas.
- **Atlantis**: de código abierto y autoalojado. Escucha los *pull requests* y responde a comentarios como `atlantis plan` y `atlantis apply`, publicando el resultado en el propio PR.
- **Plataformas comerciales** como Spacelift, env0 o Scalr, que ofrecen funciones parecidas y admiten también OpenTofu.

## Depurar Terraform

Cuando un error no se entiende, los registros internos de Terraform suelen dar la pista:

```console
$ TF_LOG=DEBUG terraform plan
$ TF_LOG=DEBUG TF_LOG_PATH=terraform.log terraform plan
$ TF_LOG_PROVIDER=TRACE terraform apply     # solo los registros de los proveedores
```

- `TF_LOG` admite `TRACE` (lo más detallado), `DEBUG`, `INFO`, `WARN` y `ERROR`, y además `JSON` para obtener los registros en ese formato.
- `TF_LOG_PATH` los guarda en un archivo en lugar de mostrarlos por pantalla.
- `TF_LOG_CORE` y `TF_LOG_PROVIDER` separan los registros del núcleo de Terraform y los de los proveedores. En los de los proveedores verás las peticiones HTTP a la API, a menudo la clave de un error.
- Si Terraform falla de forma inesperada (*panic*), escribe un `crash.log` con la traza.

::: danger Los registros pueden contener secretos
Con `DEBUG` o `TRACE`, las peticiones a la API aparecen completas, con tokens y valores sensibles. No compartas esos archivos sin revisarlos y no los dejes activados en un pipeline.
:::

::: exam
Muy preguntado: los niveles de `TF_LOG` y para qué sirve `TF_LOG_PATH`; qué ofrece HCP Terraform (ejecución remota, workspaces, registro privado, Sentinel, flujo basado en VCS); que `terraform apply tfplan` no pide confirmación; y qué versionar en Git (el lock file sí, el estado no).
:::

## Laboratorio: un pipeline completo

::: lab labs/16-equipo
Recorrerás con un pipeline local las etapas de un CI real, bloquearás cambios peligrosos con políticas sobre el plan, detectarás deriva y leerás los registros internos de Terraform.
:::

```tree
labs/16-equipo/
├── pipeline.sh                # fmt → validate → tflint → trivy → plan → políticas
├── politicas/revisar-plan.sh  # políticas sobre el plan en JSON
├── infra/                     # la configuración que recorre el pipeline
└── ejemplos/                  # GitHub Actions, .gitignore, pre-commit
```

**1. Ejecuta el pipeline.**

```console
$ lab go 16
$ cat pipeline.sh
$ ./pipeline.sh
▶ 1/7 Formato
...
▶ 7/7 Políticas
  ✓ El plan no destruye recursos
  ✓ Todos los contenedores tienen la etiqueta curso=terraform
✓ Pipeline completado
```

**2. Aplica el plan revisado.**

```console
$ ./pipeline.sh --aplicar
$ curl -s localhost:8102 || curl -s host.docker.internal:8102
<h1>Versión 1.0.0</h1>
```

Con `--aplicar`, el script ejecuta `terraform apply tfplan`: el mismo plan que pasó las comprobaciones, sin pedir confirmación.

**3. Un cambio inocente.** En `infra/main.tf`, cambia el valor por defecto de `version_web` a `"1.1.0"` y ejecuta el pipeline:

```console
$ ./pipeline.sh
Plan: 1 to add, 0 to change, 1 to destroy.
  ✗ El plan destruye: docker_container.web
✗ Pipeline detenido en: políticas
```

Cambiar el contenido subido al contenedor lo **sustituye**, y una sustitución es una destrucción. La política lo ha detectado aunque el cambio parecía inofensivo. Si es intencionado:

```console
$ PERMITIR_DESTRUIR=1 ./pipeline.sh --aplicar
```

**4. Explora el plan en JSON.**

```console
$ cd infra
$ terraform plan -out=tfplan && terraform show -json tfplan > plan.json
$ jq '.resource_changes[] | {address, actions: .change.actions}' plan.json
$ jq '.planned_values.root_module.resources[] | select(.type=="docker_container") | .values.ports' plan.json
```

**5. Rompe el pipeline a propósito.** Prueba cada uno de estos cambios, ejecuta `../pipeline.sh` (o `./pipeline.sh` desde la carpeta del lab) y deshazlo antes del siguiente:

- Desalinea un `=` en `main.tf` → falla en *Formato*.
- Cambia el puerto externo a `9000` → falla en *Políticas*.
- Borra el recurso `aws_s3_bucket_public_access_block` → falla en *Seguridad*, antes incluso de llegar a las políticas.

**6. Detecta la deriva.**

```console
$ terraform plan -detailed-exitcode > /dev/null; echo $?
0
$ docker rm -f curso-16-web
$ terraform plan -detailed-exitcode > /dev/null; echo $?
2
```

**7. Mira dentro de Terraform.**

```console
$ TF_LOG=DEBUG TF_LOG_PATH=terraform.log terraform plan > /dev/null
$ wc -l terraform.log
$ grep -m3 "HTTP Request Sent" terraform.log
$ rm terraform.log
```

Ahí están las peticiones del proveedor de AWS a Moto. Al terminar, ejecuta `terraform destroy` y borra `tfplan` y `plan.json`.

**8. Llévatelo a tu proyecto.** Revisa los archivos de `ejemplos/`: el workflow de GitHub Actions con OIDC, comentario del plan en el PR y apply con aprobación; el `.gitignore`; y la configuración de *pre-commit* que ejecuta las comprobaciones antes de cada *commit*.

:::: challenge
Añade una quinta política a `politicas/revisar-plan.sh`: ninguna imagen de Docker puede usar la etiqueta `latest` ni omitir la etiqueta (por ejemplo, `nginx` a secas). Comprueba que el pipeline falla si cambias la imagen a `nginx`.

::: solution
```bash
# 5. Las imágenes usan una versión concreta, nunca latest.
sin_version=$(jq -r '[.planned_values.root_module.resources[]?
  | select(.type == "docker_image") | .values.name
  | select(endswith(":latest") or (contains(":") | not))] | join(", ")' "$PLAN")
if [[ -z "$sin_version" ]]; then
  ok "Las imágenes usan una versión concreta"
else
  fallo "Imágenes sin versión fija: $sin_version"
fi
```

Colócalo antes de la última línea (`exit ...`). Con `name = "nginx"`, la política muestra `✗ Imágenes sin versión fija: nginx`. Una imagen sin versión fija hace que dos despliegues del mismo código puedan ejecutar software distinto, que es justo lo que Terraform intenta evitar.
:::
::::

```quiz
? ¿Qué archivo debe versionarse en Git?
- terraform.tfstate
- El directorio .terraform
+ .terraform.lock.hcl
- El archivo tfplan
> El lock file garantiza que todo el equipo y el CI usan las mismas versiones de los proveedores. El estado va en un backend remoto y el plan puede contener secretos.

? Ejecutas terraform apply tfplan, pero alguien aplicó otro cambio después de generar ese plan. ¿Qué ocurre?
- Terraform aplica el plan y sobrescribe el otro cambio
- Terraform recalcula el plan y pide confirmación
+ Terraform se niega con "Saved plan is stale"
- Terraform aplica solo los recursos que no han cambiado
> Un plan guardado solo es válido sobre el estado del que partió. Hay que generar uno nuevo.

? Una tarea nocturna ejecuta terraform plan -detailed-exitcode. ¿Qué indica el código de salida 2?
- Que hubo un error
- Que no hay cambios
+ Que hay cambios pendientes: deriva o código sin aplicar
- Que el estado está bloqueado
> 0 significa sin cambios, 1 error y 2 cambios. Es la base de la detección de deriva.

? ¿Sobre qué se evalúan normalmente las políticas como código (OPA, Sentinel)?
- Sobre los archivos .tf sin procesar
+ Sobre el plan, en su representación JSON (terraform show -json)
- Sobre el archivo de lock
- Sobre los registros de TF_LOG
> El plan en JSON incluye cada cambio con sus acciones y valores antes y después, que es lo que la política necesita evaluar.

? ¿Qué variable guarda los registros de depuración de Terraform en un archivo?
- TF_LOG_FILE
+ TF_LOG_PATH
- TF_DEBUG
- TF_LOG_OUTPUT
> TF_LOG fija el nivel (TRACE, DEBUG, INFO, WARN, ERROR) y TF_LOG_PATH, el archivo de destino.

? En un pipeline, ¿cuál es la forma recomendada de dar credenciales de la nube a Terraform?
- Claves de acceso fijas guardadas en el repositorio
- Claves de acceso fijas guardadas como secretos del CI
+ Credenciales temporales obtenidas con OIDC, con un rol de solo lectura para el plan y otro para el apply
- La cuenta personal de la persona que hace el merge
> OIDC elimina las claves de larga duración, y separar roles limita lo que puede hacer un pull request.

? ¿Cuál de estas funciones NO es propia de HCP Terraform?
- Ejecución remota de plan y apply
- Registro privado de módulos
- Políticas con Sentinel
+ Sustituir al proveedor de AWS para crear recursos
> HCP Terraform orquesta las ejecuciones, el estado y la gobernanza, pero los recursos los siguen creando los proveedores de siempre.
```
