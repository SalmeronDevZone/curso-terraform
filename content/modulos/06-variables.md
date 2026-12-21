---
title: Variables, outputs y locals
short: Variables y outputs
stage: nucleo
duration: 65
lab: 06-variables
summary: Cómo parametrizar una configuración con variables tipadas y validadas, qué orden de precedencia siguen sus valores, cómo tratar los secretos y cuándo usar outputs y locals.
objectives:
  - Declarar variables con tipo, valor por defecto, descripción y reglas de validación
  - Aplicar el orden de precedencia de los valores (TF_VAR, tfvars, auto.tfvars, -var)
  - Tratar datos sensibles sabiendo qué protege sensitive y qué no
  - Exponer información con outputs y simplificar expresiones con locals
---

Hasta ahora todos los valores estaban escritos directamente en el código. Eso sirve para un ejemplo, pero no para la vida real: el mismo código tiene que desplegar *desarrollo* con un puerto y *producción* con otro, o servir a otro equipo con su propio nombre de proyecto. Este módulo te enseña a convertir una configuración en algo **parametrizable**, con una interfaz clara de entrada (variables) y de salida (outputs).

La analogía con una función es útil: las **variables** son los parámetros, los **locals** son variables internas y los **outputs** son el valor de retorno.

## Variables de entrada

Una variable se declara con un bloque `variable` y se usa con `var.<nombre>`:

```hcl title="variables.tf"
variable "entorno" {
  description = "Entorno de despliegue: dev, staging o prod"
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.entorno)
    error_message = "El entorno debe ser dev, staging o prod."
  }
}

variable "puerto" {
  description = "Puerto en el que se publica la web"
  type        = number
  default     = 8082
}
```

Todos sus argumentos son opcionales:

| Argumento | Para qué sirve |
|---|---|
| `type` | Restringe el tipo de valor aceptado. Si falta, se acepta cualquiera (`any`). |
| `default` | Valor si nadie asigna otro. **Sin default, la variable es obligatoria.** |
| `description` | Documenta la variable. La leen las personas, `terraform-docs` y el Registry. |
| `validation` | Reglas adicionales sobre el valor, con mensaje de error propio. |
| `sensitive` | Oculta el valor en la salida de plan y apply. |
| `nullable` | Si es `false`, impide asignar `null` (por defecto `true`). |
| `ephemeral` | El valor no se guarda ni en el plan ni en el estado (Terraform 1.10+, módulo 15). |

::: tip Una buena variable
Siempre con `type` y `description`. Con `default` solo si existe un valor razonable para la mayoría de los casos. Y con `validation` si un valor incorrecto provocaría un error confuso más adelante: es mucho mejor fallar en el plan con un mensaje claro que a mitad del apply con un error de la API.
:::

### Tipos de variables

Puedes usar cualquier tipo del módulo 03, también anidados:

```hcl
variable "zonas"      { type = list(string) }
variable "etiquetas"  { type = map(string) }
variable "puertos"    { type = set(number) }

variable "servidor" {
  type = object({
    nombre  = string
    cpu     = number
    discos  = optional(list(number), [20])   # atributo opcional con valor por defecto
    publico = optional(bool, false)
  })
}
```

Los atributos **`optional()`** permiten que quien use la variable omita parte del objeto. El segundo argumento es el valor por defecto; sin él, el atributo omitido vale `null`. Es la forma idiomática de diseñar variables complejas con valores razonables.

### Validación

Cada bloque `validation` tiene una `condition` (una expresión que debe ser `true`) y un `error_message`. Puedes poner varios bloques en la misma variable:

```hcl
variable "proyecto" {
  type = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,20}$", var.proyecto))
    error_message = "Usa minúsculas, números o guiones (3 a 21 caracteres)."
  }
}

variable "puerto" {
  type = number

  validation {
    condition     = var.puerto >= 1024 && var.puerto <= 65535
    error_message = "Usa un puerto entre 1024 y 65535."
  }

  # Desde Terraform 1.9, la condición puede usar otras variables.
  validation {
    condition     = var.entorno != "prod" || var.puerto != 8082
    error_message = "El puerto 8082 está reservado para dev."
  }
}
```

La función `can()` devuelve `false` en lugar de fallar si la expresión produce un error: es la forma habitual de validar con expresiones regulares o conversiones.

```console
$ terraform plan -var entorno=qa
╷
│ Error: Invalid value for variable
│
│   on variables.tf line 15:
│   15: variable "entorno" {
│
│ El entorno debe ser dev, staging o prod.
╵
```

## Asignar valores a las variables

Hay cinco formas de dar valor a una variable:

**1. Variables de entorno** con el prefijo `TF_VAR_`:

```console
$ export TF_VAR_entorno=dev
```

**2. El archivo `terraform.tfvars`** (o `terraform.tfvars.json`), que se carga automáticamente:

```hcl title="terraform.tfvars"
proyecto = "tienda"
etiquetas_extra = {
  equipo = "plataforma"
}
```

**3. Archivos `*.auto.tfvars`** (o `*.auto.tfvars.json`): también se cargan solos, en orden alfabético.

**4. Archivos explícitos** con `-var-file`:

```console
$ terraform plan -var-file=entornos/prod.tfvars
```

**5. Valores sueltos** con `-var`:

```console
$ terraform plan -var entorno=prod -var 'zonas=["a","b"]'
```

Si una variable obligatoria no recibe valor por ninguna vía, Terraform la **pide de forma interactiva**. En automatización, usa `-input=false` para que falle en lugar de quedarse esperando.

### Orden de precedencia

Cuando una variable recibe valor por varias vías, **gana la que se carga más tarde**. El orden es:

```mermaid
flowchart LR
  D["default<br/>del bloque variable"] --> E["TF_VAR_*<br/>variables de entorno"]
  E --> T["terraform.tfvars"]
  T --> J["terraform.tfvars.json"]
  J --> A["*.auto.tfvars<br/>orden alfabético"]
  A --> C["-var y -var-file<br/>en el orden escrito"]
```

De izquierda a derecha, cada fuente **sobrescribe** a las anteriores. Las opciones de línea de comandos tienen la última palabra, y entre ellas gana la que aparece después en el comando.

::: exam
Este orden se pregunta casi seguro. Memorízalo: **entorno → terraform.tfvars → terraform.tfvars.json → \*.auto.tfvars → -var / -var-file**. Y recuerda que un `.tfvars` cualquiera (por ejemplo `prod.tfvars`) **no** se carga solo: necesita `-var-file`.
:::

## Datos sensibles

Marcar una variable con `sensitive = true` hace que Terraform **oculte su valor** en la salida de `plan` y `apply`:

```hcl
variable "token_api" {
  type      = string
  sensitive = true
}
```

```plan
  + resource "docker_container" "web" {
      + env  = (sensitive value)
      + name = "curso-06-tienda-dev"
    }
```

La marca **se propaga**: cualquier valor calculado a partir de una variable sensible también es sensible. Por eso aparece oculta toda la lista `env`, no solo el token. Si intentas exponer un valor sensible en un output sin marcarlo, Terraform da un error.

::: danger sensitive no cifra nada
`sensitive` solo oculta el valor **en la pantalla**. El valor sigue guardado **en texto plano en el estado** y en los archivos de plan. Por eso el estado debe tratarse siempre como un secreto: almacenamiento cifrado, acceso restringido y nunca en Git (módulo 10). Para que un secreto no llegue al estado existen los valores efímeros y los argumentos *write-only*, que veremos en el módulo 15.
:::

Algunas reglas prácticas para los secretos:

- No pongas secretos en `default` ni en `.tfvars` versionados.
- Pásalos con `TF_VAR_...` desde un gestor de secretos o desde el almacén de secretos de tu CI.
- Mejor aún: no los pases. Lee el secreto en tiempo de ejecución desde un gestor (AWS Secrets Manager, Vault) con un data source o un recurso efímero.
- La función `nonsensitive()` quita la marca. Úsala solo cuando tengas claro que el valor derivado no revela el secreto (por ejemplo, su longitud).

## Outputs

Los outputs exponen valores de tu configuración. Sirven para tres cosas:

1. **Mostrar información útil** tras el apply: una URL, una IP, un identificador.
2. **Devolver valores desde un módulo hijo** a quien lo llama (módulo 11).
3. **Compartir datos entre configuraciones** a través del estado remoto (módulo 10).

```hcl title="outputs.tf"
output "url" {
  description = "URL de la web desplegada"
  value       = "http://localhost:${var.puerto}"
}

output "token" {
  value     = var.token_api
  sensitive = true
}
```

Los outputs se guardan en el estado y se consultan con `terraform output`:

```console
$ terraform output
contenedor = "curso-06-tienda-dev"
token = <sensitive>
url = "http://localhost:8082"

$ terraform output -raw url
http://localhost:8082

$ terraform output -json | jq -r .token.value
secreto-123
```

`-raw` devuelve el valor sin comillas (ideal para scripts) y `-json` devuelve todos los outputs como JSON. Fíjate en el último comando: `-json` y `-raw` **sí muestran** los valores sensibles. Otra prueba de que `sensitive` protege la pantalla, no el dato.

Un output también admite `depends_on` y bloques `precondition` (módulo 08) para garantizar una condición antes de exponer el valor.

## Locals

Los **valores locales** dan nombre a una expresión para reutilizarla dentro del módulo:

```hcl title="locals.tf"
locals {
  nombre_base = "${var.proyecto}-${var.entorno}"
  es_prod     = var.entorno == "prod"

  etiquetas = merge(
    { proyecto = var.proyecto, entorno = var.entorno },
    var.etiquetas_extra,
  )
}

resource "docker_container" "web" {
  name    = "curso-06-${local.nombre_base}"
  restart = local.es_prod ? "unless-stopped" : "no"
}
```

Úsalos para **eliminar repetición** (un prefijo de nombres usado en veinte recursos) y para **dar significado** a una expresión (`local.es_prod` se entiende mejor que `var.entorno == "prod"` repetido). No los uses para todo: un local que solo envuelve una variable (`local.puerto = var.puerto`) añade una indirección sin aportar nada.

## Variables, locals y outputs: resumen

| | `variable` | `locals` | `output` |
|---|---|---|---|
| Analogía | Parámetro de una función | Variable interna | Valor de retorno |
| Quién fija el valor | Quien usa el módulo | El propio módulo | El propio módulo |
| Se puede cambiar desde fuera | Sí | No | No |
| Referencia | `var.nombre` | `local.nombre` | `module.<m>.nombre` desde fuera |
| Se guarda en el estado | No como tal | No | Sí |

## Laboratorio: una web parametrizada

::: lab labs/06-variables
Una web en un contenedor nginx parametrizada con variables tipadas y validadas, archivos `.tfvars` por entorno, un secreto y outputs.
:::

```tree
labs/06-variables/
├── versions.tf
├── variables.tf          # entradas con tipos y validaciones
├── locals.tf             # nombres, etiquetas y la página HTML
├── main.tf               # imagen y contenedor
├── outputs.tf
├── terraform.tfvars      # valores comunes (se carga solo)
└── entornos/
    ├── dev.tfvars
    └── prod.tfvars
```

**1. Primer intento.**

```console
$ lab go 06
$ terraform init
$ terraform plan
var.entorno
  Entorno de despliegue: dev, staging o prod

  Enter a value:
```

Terraform pide `entorno` porque no tiene default. Escribe `qa` y lee el error de validación. Vuelve a ejecutarlo con `-input=false` y observa que, en lugar de preguntar, falla.

**2. Despliega desarrollo.** El token es un secreto: pásalo por variable de entorno.

```console
$ export TF_VAR_token_api="secreto-de-prueba"
$ terraform apply -var-file=entornos/dev.tfvars
```

En el plan, busca `env = (sensitive value)`. Abre **http://localhost:8082**.

**3. Consulta los outputs.**

```console
$ terraform output
$ terraform output -raw url
$ terraform output -raw token
$ grep -c secreto-de-prueba terraform.tfstate
```

El último comando demuestra que el secreto está en el estado en texto plano.

**4. Experimenta con la precedencia.** Ejecuta un plan en cada caso y fíjate en el puerto:

```console
$ terraform plan -var-file=entornos/dev.tfvars -var puerto=9000
$ echo 'puerto = 9100' > zz.auto.tfvars
$ terraform plan -var-file=entornos/dev.tfvars
$ TF_VAR_puerto=9200 terraform plan -var-file=entornos/dev.tfvars
$ rm zz.auto.tfvars
```

¿Por qué en el segundo caso el puerto sigue siendo 8082, aunque `zz.auto.tfvars` diga 9100? Porque `-var-file` se procesa después que los `.auto.tfvars`. ¿Y en el tercero? `TF_VAR_` tiene la menor prioridad.

**5. Cambia a producción con el mismo estado.**

```console
$ terraform plan -var-file=entornos/prod.tfvars
```

El plan **reemplaza** el contenedor de dev por el de prod: con un único estado solo puede existir un despliegue. Así no se gestionan entornos; en el módulo 12 verás cómo hacerlo bien. No apliques este plan.

**6. Destruye.**

```console
$ terraform destroy -var-file=entornos/dev.tfvars
```

:::: challenge
1. Añade una validación al `puerto` que impida usar el 8082 cuando el entorno es `prod`.
2. Añade una variable opcional `aviso` (string, por defecto `null`) que, si tiene valor, muestre el texto en la página.

::: solution
```hcl
variable "puerto" {
  # ...
  validation {
    condition     = var.entorno != "prod" || var.puerto != 8082
    error_message = "El puerto 8082 está reservado para dev: en prod usa otro."
  }
}

variable "aviso" {
  description = "Mensaje opcional que se muestra en la página. null = sin aviso"
  type        = string
  default     = null
}
```

En la plantilla HTML de `locals.tf`, una directiva muestra el aviso solo si no es `null`:

```hcl
%{if var.aviso != null}<p>${var.aviso}</p>%{endif}
```

Pruébalo con `terraform plan -var-file=entornos/dev.tfvars -var "aviso=Mantenimiento a las 18:00"`. Solución completa en `labs/06-variables/solucion/`.
:::
::::

```quiz
? La variable region recibe valor por TF_VAR_region, por terraform.tfvars y por -var en la línea de comandos. ¿Qué valor usa Terraform?
- El de TF_VAR_region
- El de terraform.tfvars
+ El de -var
- Terraform muestra un error por valores duplicados
> La línea de comandos (-var y -var-file) tiene la máxima prioridad; las variables de entorno, la mínima.

? Tienes un archivo prod.tfvars en la raíz del proyecto. ¿Se carga automáticamente?
- Sí, todos los .tfvars se cargan solos
+ No: solo se cargan solos terraform.tfvars(.json) y *.auto.tfvars(.json); prod.tfvars necesita -var-file
- Sí, si la variable entorno vale prod
- Solo con terraform init
> La carga automática se limita a terraform.tfvars, terraform.tfvars.json y los archivos *.auto.tfvars.

? Marcas una variable con sensitive = true. ¿Qué afirmación es correcta?
- El valor se cifra en el estado
- El valor no se guarda en el estado
+ El valor se oculta en la salida de plan y apply, pero se guarda en texto plano en el estado
- El valor no puede usarse en recursos
> sensitive solo afecta a lo que se muestra. El estado contiene el valor real, por eso hay que protegerlo.

? Una variable no tiene default ni recibe valor por ninguna vía, y ejecutas terraform plan -input=false. ¿Qué ocurre?
- Usa null
- Usa una cadena vacía
+ Falla con un error porque falta el valor de una variable obligatoria
- Pide el valor de forma interactiva
> Sin -input=false la pediría por teclado. Con -input=false, típico en CI, el plan falla.

? ¿Para qué sirve optional() en un tipo object?
+ Para que un atributo pueda omitirse al asignar la variable, con un valor por defecto opcional
- Para que la variable entera sea opcional
- Para marcar un atributo como sensible
- Para permitir atributos que no están declarados en el tipo
> optional(tipo, default) define atributos que pueden faltar en el valor; si falta, toma el default indicado o null.

? ¿Qué comando muestra el valor de un output sin comillas, listo para usarlo en un script?
- terraform output -json
+ terraform output -raw nombre
- terraform show -output nombre
- terraform console nombre
> -raw imprime el valor tal cual. Solo funciona con valores de tipo string, number o bool.
```
