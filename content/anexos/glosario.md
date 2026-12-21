---
title: Glosario
summary: Los términos de Terraform y de la infraestructura como código usados en el curso, con su equivalente en inglés y el módulo donde se explican.
---

Entre paréntesis, el término en inglés tal como aparece en la documentación y en los mensajes de Terraform. El número indica el módulo del curso donde se explica.

## A

**Acción** (*action*). Operación que implementa un proveedor (invocar una función, invalidar una caché…) y que aparece en el plan. Se declara con un bloque `action` y se dispara con `action_trigger` o con `terraform apply -invoke`. Terraform 1.14+. → 14

**Alias de proveedor** (*provider alias*). Segunda configuración del mismo proveedor (otra región, otra cuenta), que los recursos eligen con `provider = aws.europa`. → 4

**Apply**. Operación que ejecuta los cambios de un plan sobre la infraestructura real y actualiza el estado. → 2

**Argumento** (*argument*). Valor que asignas dentro de un bloque: `bucket = "logs"`. Lo que tú escribes. → 3

**Atributo** (*attribute*). Valor que expone un recurso o data source y que puedes leer desde otras partes: `aws_s3_bucket.logs.arn`. Incluye los argumentos y los valores calculados por el proveedor. → 5

## B

**Backend**. Lugar donde Terraform guarda el estado y que gestiona su bloqueo: `local`, `s3`, `azurerm`, `gcs`… → 10

**Bloque** (*block*). Unidad de configuración de HCL con un tipo, etiquetas opcionales y un cuerpo entre llaves: `resource "aws_s3_bucket" "logs" { ... }`. → 3

**Bloqueo del estado** (*state locking*). Mecanismo que impide que dos operaciones modifiquen el mismo estado a la vez. En S3 se activa con `use_lockfile = true`. → 10

**Bootstrap**. Configuración inicial, con estado local, que crea los recursos que necesita el backend remoto (por ejemplo, su bucket). → 10

## C

**Check**. Bloque que comprueba una condición en cada plan y apply y, si falla, solo muestra un aviso. Puede incluir su propio data source. → 15

**Configuración parcial** (*partial configuration*). Técnica para dejar argumentos fuera del bloque `backend` y pasarlos en `init` con `-backend-config`. → 10

**Connection**. Bloque que indica cómo conectarse por SSH o WinRM a una máquina para los provisioners `file` y `remote-exec`. → 14

**count**. Meta-argumento que crea N instancias idénticas de un recurso o módulo, identificadas por índice (`[0]`, `[1]`…). → 8

## D

**Data source** (fuente de datos). Bloque `data` que **lee** información existente del proveedor sin crear nada. → 5

**Dependencia implícita** (*implicit dependency*). Orden que Terraform deduce cuando un objeto referencia a otro. Es la forma preferida de expresar dependencias. → 5

**depends_on**. Meta-argumento para declarar una dependencia explícita que Terraform no puede deducir de las referencias. → 5

**Deriva** (*drift*). Diferencia entre la infraestructura real y el estado, causada por cambios hechos fuera de Terraform. → 9, 16

**Dirección** (*address*). Identificador de un objeto en el estado: `module.red.aws_vpc.this` o `aws_s3_bucket.logs["dev"]`. → 9

**dynamic**. Bloque que genera bloques anidados repetidos a partir de una colección. → 7

## E

**Efímero** (*ephemeral*). Valor que existe durante una ejecución pero no se guarda en el plan ni en el estado: variables y outputs con `ephemeral = true` y recursos `ephemeral`. Terraform 1.10+. → 15

**Estado** (*state*). Archivo JSON donde Terraform registra qué objetos reales gestiona y sus atributos. Puede contener secretos. → 9

**Expresión** (*expression*). Cualquier cosa que produce un valor: literales, referencias, operadores, condicionales, `for`, llamadas a funciones. → 7

## F

**for_each**. Meta-argumento que crea una instancia por cada elemento de un mapa o conjunto, identificada por su clave. Más estable que `count` cuando los elementos cambian. → 8

**Función** (*function*). Operación integrada en Terraform: `join`, `merge`, `cidrsubnet`, `templatefile`… No se pueden definir funciones propias, pero los proveedores pueden aportarlas (`provider::aws::arn_parse`). → 7

## G

**Grafo de dependencias** (*dependency graph*). Estructura que Terraform construye a partir de las referencias para decidir el orden de las operaciones y qué puede hacerse en paralelo. → 5

## H

**HCL** (*HashiCorp Configuration Language*). El lenguaje declarativo en el que se escriben las configuraciones de Terraform. → 3

**HCP Terraform**. Plataforma de HashiCorp (antes Terraform Cloud) para ejecutar Terraform en remoto con estado, workspaces, políticas y registro privado. Su versión autoalojada es Terraform Enterprise. → 10, 16

## I

**IaC** (*Infrastructure as Code*, infraestructura como código). Práctica de definir la infraestructura en archivos de texto versionados en lugar de configurarla a mano. → 1

**Idempotencia** (*idempotency*). Propiedad por la que aplicar la misma configuración varias veces produce el mismo resultado: el segundo `apply` no cambia nada. → 1

**Import**. Operación que añade al estado un objeto que ya existe, enlazándolo con un bloque `resource`. Con un bloque `import` o con `terraform import`. → 9, 13

**Infraestructura inmutable** (*immutable infrastructure*). Enfoque en el que los servidores no se modifican: se sustituyen por otros nuevos, construidos a partir de una imagen. → 1, 14

**Init**. Comando que prepara un directorio: descarga proveedores y módulos y configura el backend. → 2

**Interpolación** (*interpolation*). Inserción de una expresión dentro de una cadena: `"app-${var.entorno}"`. → 3

## L

**Lifecycle**. Bloque que modifica el comportamiento de un recurso: `create_before_destroy`, `prevent_destroy`, `ignore_changes`, `replace_triggered_by`, condiciones. → 8

**Lineage**. Identificador único que Terraform asigna a un estado al crearlo y que impide mezclarlo con otro distinto. → 9

**Local** (valor local, *local value*). Nombre para una expresión dentro de un módulo, declarado en `locals` y usado como `local.nombre`. → 6

**Lock file** (archivo de bloqueo de dependencias). `.terraform.lock.hcl`: registra la versión exacta y los hashes de cada proveedor. Se versiona en Git. → 4

## M

**Meta-argumento** (*meta-argument*). Argumento que entiende Terraform en cualquier recurso o módulo: `count`, `for_each`, `depends_on`, `provider`, `lifecycle`. → 8

**Mock provider** (proveedor simulado). Proveedor falso que usa `terraform test` para probar la lógica de un módulo sin llamar a ninguna API. → 15

**Módulo** (*module*). Conjunto de archivos `.tf` en un directorio. El **módulo raíz** es el directorio donde ejecutas Terraform; los **módulos hijos** son los que llamas con bloques `module`. → 11

**moved**. Bloque que indica que un objeto ha cambiado de dirección (renombrado, movido a un módulo, de `count` a `for_each`) para que Terraform no lo destruya y recree. → 8, 13

## O

**OpenTofu**. Bifurcación de código abierto de Terraform, mantenida por la Linux Foundation y compatible en la mayoría de los casos. Su comando es `tofu`. → 0, 1

**Output** (valor de salida). Valor que un módulo expone: en el módulo raíz se muestra tras el apply; en un módulo hijo es su interfaz hacia fuera. → 6

## P

**Plan**. Cálculo de las diferencias entre la configuración y el estado, con las acciones necesarias para reconciliarlas. Se puede guardar con `-out`. → 2

**Policy as code** (políticas como código). Reglas de la organización que se comprueban automáticamente sobre el plan, con herramientas como OPA o Sentinel. → 16

**Precondition / postcondition**. Condiciones dentro de `lifecycle` que se comprueban antes o después de planificar o aplicar un recurso y que, si fallan, detienen la operación. → 8

**Proveedor** (*provider*). Plugin que traduce los recursos de Terraform en llamadas a la API de una plataforma: AWS, Azure, Docker, Kubernetes… → 4

**Provisioner**. Bloque que ejecuta comandos locales o remotos al crear o destruir un recurso. Último recurso: no aparece en el plan. → 14

## R

**Recurso** (*resource*). Objeto de infraestructura que Terraform crea y gestiona, declarado con un bloque `resource`. → 5

**Refresh**. Lectura del estado real de los objetos para actualizar el estado antes de planificar. `-refresh-only` lo hace sin cambiar recursos. → 9

**Registry**. Catálogo público de proveedores y módulos en registry.terraform.io. También existen registros privados. → 4, 11

**removed**. Bloque que saca un recurso de la configuración, con la opción de no destruirlo (`destroy = false`). → 13

## S

**Sensitive**. Marca que oculta un valor en la salida de plan y apply. **No** impide que se guarde en el estado. → 6, 15

**Sentinel**. Lenguaje de políticas de HashiCorp integrado en HCP Terraform. → 16

**Serial**. Número del estado que aumenta con cada escritura y permite detectar versiones antiguas. → 9

**Splat**. Operador `[*]` que extrae un atributo de todos los elementos de una lista: `aws_instance.web[*].id`. → 7

**Stacks**. Funcionalidad de HCP Terraform para definir componentes una vez y desplegarlos en varios entornos. → 12

## T

**Tainted**. Marca de un recurso que existe pero no es fiable (por ejemplo, tras fallar un provisioner). Terraform lo sustituirá en el siguiente apply. → 14

**terraform_data**. Recurso integrado que guarda un valor en el estado y sirve para provisioners y disparadores sin crear nada fuera. Sustituye a `null_resource`. → 8, 14

**Terragrunt**. Herramienta externa que envuelve Terraform para reducir la repetición de backends y configuraciones entre muchos entornos. → 12

**terraform test**. Framework de pruebas integrado: archivos `.tftest.hcl` con bloques `run` y aserciones. → 15

**tfvars**. Archivo con valores para las variables de entrada: `terraform.tfvars`, `*.auto.tfvars` o cualquiera pasado con `-var-file`. → 6

**Tipo** (*type constraint*). Restricción del tipo de una variable: `string`, `number`, `bool`, `list(...)`, `map(...)`, `object({...})`… → 6

## V

**Validation**. Regla dentro de un bloque `variable` que rechaza valores no válidos con un mensaje propio. → 6

**Variable de entrada** (*input variable*). Parámetro de un módulo, declarado con un bloque `variable` y usado como `var.nombre`. → 6

**Versionado semántico** (*semantic versioning*). Esquema `MAYOR.MENOR.PARCHE` que usan proveedores y módulos; las restricciones como `~> 6.0` se basan en él. → 4, 11

## W

**Workspace**. En la CLI, cada uno de los estados con nombre de un mismo directorio y backend. En HCP Terraform, una unidad completa con configuración, estado, variables y permisos. → 12

**Write-only** (argumento de solo escritura). Argumento que Terraform envía al proveedor pero no guarda en el estado, como `value_wo`. Se acompaña de un argumento `_version`. Terraform 1.11+. → 15
