---
title: Preparar la certificación
summary: Cómo preparar el examen HashiCorp Certified Terraform Associate (004) con este curso, qué objetivos cubre cada módulo, qué estudiar aparte y un simulacro final.
---

La certificación **HashiCorp Certified: Terraform Associate** acredita los conocimientos básicos y la soltura con Terraform que este curso ha trabajado. Este anexo te ayuda a convertir lo aprendido en un examen aprobado.

::: warning Comprueba siempre la información oficial
Los datos de este anexo corresponden a la versión **004** del examen, consultada en diciembre de 2026. HashiCorp actualiza los objetivos, el precio y las condiciones: antes de inscribirte, revisa la [página oficial de la certificación](https://developer.hashicorp.com/certifications/terraform-associate) y la [lista de contenidos del examen](https://developer.hashicorp.com/terraform/tutorials/certification-004/associate-review-004).
:::

## El examen

| | Terraform Associate (004) |
|---|---|
| Formato | Preguntas de opción múltiple, en línea con supervisión (*online proctored*) |
| Duración | 1 hora |
| Idioma | Inglés |
| Precio | 70,50 USD más impuestos locales; no incluye repetición gratuita |
| Validez | 2 años |
| Versión de Terraform | 1.12 |
| Requisitos | Manejo básico de la terminal y nociones de arquitectura local y en la nube |

HashiCorp no publica el número de preguntas ni la nota de corte. El examen **no exige conocer ningún proveedor concreto**: los ejemplos pueden usar AWS, pero lo que se evalúa es Terraform.

::: note Funciones posteriores a Terraform 1.12
El curso usa Terraform 1.17, así que incluye funciones que el examen 004 no evalúa: las **acciones** y **`terraform query`** (1.14). En cambio, los valores efímeros (1.10) y los argumentos write-only (1.11) sí entran.
:::

## Objetivos del examen y módulos del curso

| Objetivo oficial | Qué incluye | Módulos |
|---|---|---|
| **1. Infraestructura como código con Terraform** | Qué es la IaC, sus ventajas, flujos multinube e híbridos | 1 |
| **2. Fundamentos de Terraform** | Instalar y versionar proveedores, cómo los usa Terraform, varios proveedores en una configuración, cómo gestiona el estado | 2, 4, 9 |
| **3. El flujo de trabajo** | `init`, `validate`, `plan`, `apply`, `destroy`, `fmt` | 2, 3, 15 |
| **4. Configuración** | `resource` y `data`, referencias, variables y outputs, tipos complejos, expresiones y funciones, dependencias (`depends_on`, `create_before_destroy`), condiciones personalizadas, datos sensibles (valores efímeros, write-only, Vault) | 5, 6, 7, 8, 15 |
| **5. Módulos** | Orígenes de módulos, ámbito de las variables, uso y versionado | 11 |
| **6. Gestión del estado** | Backend local, bloqueo, estado remoto con `backend`, deriva | 9, 10 |
| **7. Mantener la infraestructura** | Importar, inspeccionar el estado con la CLI, registros detallados (`TF_LOG`) | 9, 13, 16 |
| **8. HCP Terraform** | Crear infraestructura con HCP Terraform, colaboración y gobernanza, workspaces y proyectos, integración (`cloud`) | 10, 12, 16 |

## Lo que debes estudiar aparte

El curso funciona sin cuentas ni conexión a servicios de pago, así que dos áreas del examen solo se han visto en teoría.

**HCP Terraform (objetivo 8).** Crea una cuenta gratuita y practica:

- Crear una organización, un **proyecto** y un **workspace** de cada tipo: basado en VCS (conectado a un repositorio), basado en la CLI (bloque `cloud`) y basado en la API.
- Ejecutar `terraform login` y migrar un estado local a HCP Terraform con el bloque `cloud`.
- Definir **variables** de Terraform y de entorno en un workspace, y conjuntos de variables (*variable sets*) compartidos.
- Ver la diferencia entre un **plan especulativo** (lanzado por un PR) y una ejecución normal.
- Conocer las funciones de gobernanza: equipos y permisos, **políticas** (Sentinel y OPA), **registro privado** de módulos, **detección de deriva** y *run tasks*.

**Vault (objetivo 4).** Basta con entender la idea: Terraform puede **leer** secretos de Vault con su proveedor (un data source o, mejor, un recurso efímero) en lugar de tenerlos en variables. Repasa también que un secreto leído con un data source normal **queda en el estado**, mientras que uno leído con un recurso efímero no.

```hcl
provider "vault" {}

ephemeral "vault_kv_secret_v2" "bd" {
  mount = "secret"
  name  = "app/bd"
}

resource "aws_db_instance" "principal" {
  # ...
  password_wo         = ephemeral.vault_kv_secret_v2.bd.data["password"]
  password_wo_version = 1
}
```

## Plan de estudio

| Semana | Qué hacer |
|---|---|
| 1 | Repasa los módulos 1 a 8 leyendo los recuadros **Examen** de cada lección y repite sus cuestionarios hasta acertar el 100 %. |
| 2 | Repasa los módulos 9 a 16. Rehaz sin mirar los laboratorios de estado (9), backends (10), módulos (11) e importación (13). |
| 3 | Practica HCP Terraform con una cuenta gratuita y lee la documentación de Vault citada arriba. |
| 4 | Lee la lista oficial de contenidos y comprueba cada punto con la lista «Comprueba cada objetivo». Haz las preguntas de ejemplo oficiales y el simulacro de este anexo. |

Si ya trabajas con Terraform a diario, dos semanas pueden bastar: céntrate en la semana 3 y en la autoevaluación.

## Comprueba cada objetivo

Si sabes responder sin consultar nada, dominas el objetivo.

**Fundamentos y flujo**
- ¿Qué hace exactamente `terraform init` y cuándo hay que repetirlo?
- ¿Qué significa `~> 6.0` frente a `>= 6.0` o `~> 6.0.1`? ¿Qué guarda `.terraform.lock.hcl` y quién lo actualiza?
- ¿Qué comprueba `validate` y qué no? ¿Qué hace `fmt -check`?
- ¿Qué pasa al ejecutar `apply` sin un plan guardado? ¿Y con uno?

**Configuración**
- Diferencia entre `resource` y `data`; cómo se referencia un atributo de cada uno.
- Orden de precedencia de las variables. Diferencia entre `list`, `set`, `map`, `object` y `tuple`.
- Cuándo usar `count` y cuándo `for_each`. Qué hace un bloque `dynamic`.
- Diferencia entre `validation`, `precondition`, `postcondition` y `check`.
- Qué consigue `sensitive` y qué no. Qué son los valores efímeros y los argumentos write-only.

**Módulos**
- Formas de indicar el `source` de un módulo y cuáles admiten `version`.
- Por qué un módulo no puede leer una variable del módulo raíz directamente.
- Cómo se accede a un valor de un módulo hijo.

**Estado**
- Qué contiene el estado y por qué no se versiona en Git.
- Cómo funciona el bloqueo y qué hace `force-unlock`.
- Cómo se migra de backend local a remoto. Por qué el bloque `backend` no admite variables.
- Cómo se detecta y se corrige la deriva (`-refresh-only`).

**Mantenimiento**
- Bloque `import` frente a `terraform import`. Qué hace `-generate-config-out`.
- `state list`, `state show`, `state mv`, `state rm` y sus alternativas declarativas.
- Niveles de `TF_LOG` y para qué sirve `TF_LOG_PATH`.

**HCP Terraform**
- Qué es un workspace de HCP Terraform y en qué se diferencia de uno de la CLI.
- Los tres flujos de trabajo de un workspace (VCS, CLI, API).
- Qué ofrecen los proyectos, los equipos, los conjuntos de variables, el registro privado y las políticas.

## Consejos para el día del examen

- **Lee cada palabra.** Muchas preguntas dependen de un detalle: *always*, *never*, *only*, *by default*.
- **Las preguntas de opción múltiple pueden tener varias respuestas correctas**; el enunciado indica cuántas elegir.
- **Piensa en la forma recomendada hoy.** Si una opción usa `terraform taint` y otra `-replace`, o `terraform import` y otra el bloque `import`, la moderna suele ser la buena salvo que la pregunta diga lo contrario.
- **Ninguna pregunta exige recordar argumentos de un proveedor**: si dudas entre dos opciones que difieren en un nombre de argumento de AWS, el examen no va por ahí.
- **Prepara el entorno:** el examen es supervisado en línea. Revisa las normas oficiales (equipo, cámara, documento de identidad, mesa despejada) con antelación.

## Simulacro

Diez preguntas en inglés, con el estilo y el idioma del examen. Las explicaciones aparecen al corregir.

```quiz
? A team member runs terraform plan and sees that a resource will be replaced. Which line in the plan output shows the argument that triggers the replacement?
- # (known after apply)
+ # forces replacement
- # tainted
- # update in-place
> Cada argumento que obliga a sustituir el recurso aparece marcado con # forces replacement.

? Which of the following is NOT a benefit of storing state in a remote backend?
- Sharing state between team members
- State locking, if the backend supports it
+ Removing sensitive values from the state file
- Keeping state off local machines
> El estado remoto sigue conteniendo los valores sensibles. Por eso se cifra y se restringe el acceso.

? You need to create one resource per entry in a map variable, and entries may be removed in the future without affecting the others. What should you use?
- count = length(var.mapa)
+ for_each = var.mapa
- A dynamic block
- depends_on
> Con for_each cada instancia se identifica por su clave, así que borrar una entrada no desplaza a las demás.

? Where does Terraform store the state of a non-default CLI workspace when using the local backend?
- In .terraform/environment
+ In terraform.tfstate.d/<workspace>/terraform.tfstate
- In terraform.tfstate, under a key with the workspace name
- In ~/.terraform.d/
> .terraform/environment solo guarda el nombre del workspace seleccionado.

? What does terraform init -upgrade do?
- Upgrades Terraform to the latest version
+ Updates providers and modules to the newest versions allowed by the configured constraints
- Upgrades the state file format
- Migrates state to a new backend
> Además actualiza .terraform.lock.hcl con las nuevas versiones elegidas.

? Which statement about the sensitive argument on an output is true?
- The value is encrypted in the state file
- The value is not stored in the state file
+ The value is redacted in the CLI output but stored in plain text in the state
- The value cannot be used by other modules
> sensitive solo afecta a lo que se muestra. Para que no llegue al estado hacen falta valores efímeros o argumentos write-only.

? A check block assertion fails during terraform apply. What happens?
- The apply fails and changes are rolled back
+ Terraform reports a warning and the apply continues
- The affected resource is marked as tainted
- Terraform retries the assertion until it passes
> Los checks no bloquean. validation, precondition y postcondition sí lo hacen.

? Which environment variable can you set to write detailed Terraform logs to a file?
- TF_LOG_FILE
+ TF_LOG_PATH, together with TF_LOG
- TF_DEBUG
- TF_CLI_ARGS
> TF_LOG fija el nivel y TF_LOG_PATH el archivo. Sin TF_LOG no se generan registros.

? You have existing infrastructure created manually. What is the recommended way to bring it under Terraform management so the change can be reviewed in a plan?
- terraform import from the CLI
+ An import block in the configuration, reviewed with terraform plan
- terraform state push
- terraform apply -refresh-only
> El bloque import es declarativo: aparece en el plan y pasa por revisión. Con -generate-config-out también genera el código.

? In HCP Terraform, what is the main difference between a speculative plan and a normal run?
+ A speculative plan cannot be applied; it only shows what would change, for example on a pull request
- A speculative plan is always applied automatically
- A speculative plan runs locally instead of remotely
- A speculative plan ignores the state file
> Los planes especulativos sirven para revisar cambios antes del merge; la ejecución que aplica llega después.
```

## Enlaces oficiales

- [Página de la certificación Terraform Associate (004)](https://developer.hashicorp.com/certifications/terraform-associate)
- [Preparación del examen: ruta de aprendizaje, contenidos y preguntas de ejemplo](https://developer.hashicorp.com/terraform/tutorials/certification-004)
- [Lista de contenidos del examen 004](https://developer.hashicorp.com/terraform/tutorials/certification-004/associate-review-004)
- [Preguntas de ejemplo 004](https://developer.hashicorp.com/terraform/tutorials/certification-004/associate-questions-004)
- [Normas del examen](https://hashicorp-certifications.zendesk.com/hc/en-us/articles/26234761626125)
