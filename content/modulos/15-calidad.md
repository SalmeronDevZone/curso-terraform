---
title: Calidad, pruebas y secretos
short: Calidad
stage: profesional
duration: 80
lab: 15-calidad
summary: Detectar errores antes de que lleguen a producción con formato, validación, linters, análisis de seguridad y terraform test, y mantener los secretos fuera del estado.
objectives:
  - Encadenar fmt, validate, TFLint y Trivy y entender qué detecta cada uno
  - Escribir pruebas unitarias y de integración con terraform test y proveedores simulados
  - Usar bloques check para comprobaciones continuas que no bloquean
  - Mantener los secretos fuera del plan y del estado con valores efímeros y argumentos write-only
---

Un error en Terraform no es un error de compilación: puede ser un bucket público, un puerto abierto a Internet o una base de datos destruida. Cuanto antes lo detectes, más barato es corregirlo. Este módulo recorre las herramientas que lo hacen posible, de la más rápida (formato en milisegundos) a la más completa (pruebas que crean infraestructura real), y termina con el problema más delicado: los secretos.

## Las capas de la calidad

| Capa | Herramienta | Detecta | Tiempo |
|---|---|---|---|
| Formato | `terraform fmt` | Estilo inconsistente | Milisegundos |
| Validación | `terraform validate` | Sintaxis, referencias y tipos incorrectos | Segundos |
| Lint | TFLint | Malas prácticas, código sin usar, valores inválidos para el proveedor | Segundos |
| Seguridad | Trivy, Checkov | Configuraciones inseguras: acceso público, cifrado, puertos abiertos | Segundos |
| Pruebas unitarias | `terraform test` con mocks | Lógica del módulo: condiciones, bucles, outputs | Segundos |
| Pruebas de integración | `terraform test` con apply | Que la infraestructura real se crea como se espera | Minutos |
| Comprobación continua | Bloques `check` | Que lo desplegado sigue funcionando | En cada plan |

Las primeras capas son baratas y se ejecutan en cada cambio, incluso antes del *commit*. Las últimas son más lentas y se reservan para el pipeline.

## fmt y validate

**`terraform fmt`** reescribe los archivos con el estilo canónico: indentación de dos espacios, signos `=` alineados, espacios normalizados. También moderniza la sintaxis obsoleta (por ejemplo, convierte `"${var.x}"` en `var.x`).

```console
$ terraform fmt                  # formatea el directorio actual
$ terraform fmt -recursive       # y los subdirectorios
$ terraform fmt -check -diff     # solo comprueba y muestra las diferencias (para CI)
```

**`terraform validate`** comprueba que la configuración es coherente: sintaxis, argumentos que existen, tipos, referencias a recursos y variables declarados. No consulta ninguna API, así que no detecta un nombre de bucket ocupado ni un tipo de instancia inexistente. Necesita `init` porque usa los esquemas de los proveedores; en CI se suele ejecutar `terraform init -backend=false` para no tocar el backend.

```console
$ terraform validate
Error: Reference to undeclared resource
  on main.tf line 37:
  37:   bucket = aws_s3_bucket.dato.id
```

## TFLint

**TFLint** analiza el código en busca de problemas que `validate` no ve. Funciona con conjuntos de reglas (*rulesets*) en forma de plugins:

- El ruleset de **Terraform** (incluido) detecta variables sin tipo, declaraciones sin usar, sintaxis obsoleta, proveedores sin restricción de versión…
- Los rulesets de **AWS**, **Azure** y **Google Cloud** conocen los valores válidos de cada proveedor: avisan de un tipo de instancia que no existe o de una región mal escrita, errores que `validate` deja pasar y que solo verías al aplicar.

```hcl title=".tflint.hcl"
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

plugin "aws" {
  enabled = true
  version = "0.40.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}
```

```console
$ tflint --init           # descarga los plugins declarados
$ tflint                  # analiza el directorio actual
$ tflint --recursive      # y todos los subdirectorios
$ tflint --fix            # corrige automáticamente lo marcado como [Fixable]
```

```text
Warning: `entorno` variable has no type (terraform_typed_variables)
  on main.tf line 19:
  19: variable "entorno" {
```

## Análisis de seguridad con Trivy

**Trivy** (que absorbió al antiguo `tfsec`) compara tu código con cientos de reglas de seguridad de cada nube. Detecta buckets públicos, cifrado ausente, grupos de seguridad abiertos a Internet, logs desactivados…

```console
$ trivy config .
AWS-0107 (HIGH): Security groups should not allow unrestricted ingress to SSH or RDP from any IP address.
AWS-0086 (HIGH): S3 Access block should block public ACL
...
$ trivy config --severity HIGH,CRITICAL --exit-code 1 .
```

Con `--exit-code 1`, Trivy termina con error si encuentra problemas de la gravedad indicada, lo que permite detener un pipeline.

No todas las reglas aplican a todos los casos. Cuando un hallazgo es aceptable, se documenta la excepción **en el propio código**, justo encima del bloque y con el motivo:

```hcl
# trivy:ignore:AWS-0089 Los logs de acceso se centralizan con CloudTrail a nivel de cuenta.
resource "aws_s3_bucket" "this" {
  bucket = var.nombre
}
```

Así la excepción se revisa en el *pull request* como cualquier otro cambio. Una alternativa muy extendida a Trivy es **Checkov**, y para reglas propias de tu organización existen herramientas de *policy as code* como OPA (lo verás en el módulo siguiente).

## Validaciones dentro del código

Además de las herramientas externas, Terraform tiene sus propios mecanismos de validación. Ya conoces los tres primeros:

| Mecanismo | Dónde | Cuándo se evalúa | Si falla |
|---|---|---|---|
| `validation` | Variables | Al leer las entradas | Error: detiene el plan |
| `precondition` | Recursos, data, outputs | Antes de planificar ese objeto | Error |
| `postcondition` | Recursos, data | Tras planificarlo o aplicarlo | Error |
| `check` | Bloque independiente | Al final de cada plan y apply | **Aviso**: no bloquea |

### Bloques check

Un bloque `check` expresa algo que **debería** ser cierto sobre la infraestructura en funcionamiento, sin impedir el despliegue si no lo es. Puede incluir su propio *data source*, que solo existe dentro del check:

```hcl
check "web_responde" {
  data "http" "web" {
    url = "http://host.docker.internal:8101"
  }

  assert {
    condition     = data.http.web.status_code == 200
    error_message = "La web no responde con 200 en http://localhost:8101."
  }
}
```

Si la web está caída, `plan` y `apply` terminan bien, pero muestran un aviso. Son ideales para comprobaciones de salud, certificados a punto de caducar o configuraciones que alguien podría cambiar desde fuera. En HCP Terraform, los checks se ejecutan además de forma periódica (*health assessments*) aunque nadie lance un plan.

::: note El plan nunca dirá «No changes»
El data source de un check se vuelve a leer en cada `apply` para verificar el estado final, así que el plan siempre muestra `<= read` y `Plan: 0 to add, 0 to change, 0 to destroy`. Es el comportamiento esperado.
:::

## terraform test

El framework de pruebas integrado (Terraform 1.6+) permite probar módulos con archivos `.tftest.hcl`, escritos en HCL, en la raíz del módulo o en la carpeta `tests/`.

```tree
modulos/bucket/
├── main.tf
├── variables.tf
├── outputs.tf
└── tests/
    ├── unitarios.tftest.hcl     # proveedor simulado, sin API
    └── integracion.tftest.hcl   # crea recursos reales y los destruye
```

### Bloques run

Cada archivo contiene uno o varios bloques `run`, que se ejecutan en orden. Cada uno lanza un `plan` o un `apply` sobre el módulo y comprueba el resultado con `assert`:

```hcl title="tests/integracion.tftest.hcl"
variables {
  nombre = "curso-15-integracion"
}

run "crea_el_bucket" {
  command = apply

  assert {
    condition     = output.id == "curso-15-integracion"
    error_message = "El bucket no tiene el nombre esperado."
  }
}

run "desactiva_el_versionado" {
  command = apply

  variables {
    versionado = false
  }

  assert {
    condition     = !output.tiene_ciclo_de_vida
    error_message = "Al desactivar el versionado debe desaparecer la regla."
  }
}
```

- `command = plan` solo planifica: rápido y sin crear nada, pero los valores calculados (como un ARN) son desconocidos.
- `command = apply` (el valor por defecto) crea los recursos de verdad. Los `run` de un mismo archivo **comparten estado**: el segundo `run` actualiza lo que creó el primero. Al terminar el archivo, Terraform **destruye todo** automáticamente.
- `variables` a nivel de archivo se aplica a todos los `run`; dentro de un `run`, sobrescribe valores.
- En las condiciones puedes usar recursos (`aws_s3_bucket.this.bucket`), outputs (`output.id`), variables y locales del módulo.

### Probar que algo falla

Una validación también hay que probarla. Con `expect_failures`, el `run` pasa **solo si** falla la condición indicada:

```hcl
run "rechaza_nombres_invalidos" {
  command = plan

  variables {
    nombre = "Nombre_Con_Mayusculas"
  }

  expect_failures = [var.nombre]
}
```

Admite variables (sus `validation`), recursos y outputs (sus `precondition` y `postcondition`) y checks.

### Proveedores simulados

Las pruebas con `apply` contra una nube real son lentas, cuestan dinero y requieren credenciales. Para probar la **lógica** del módulo basta con un proveedor simulado:

```hcl title="tests/unitarios.tftest.hcl"
mock_provider "aws" {
  mock_resource "aws_s3_bucket" {
    defaults = {
      arn = "arn:aws:s3:::bucket-simulado"
    }
  }
}

run "el_arn_sale_del_proveedor" {
  command = apply

  assert {
    condition     = output.arn == "arn:aws:s3:::bucket-simulado"
    error_message = "El output arn debería exponer el ARN del bucket."
  }
}
```

Con `mock_provider`, ningún recurso llama a la API: los atributos calculados se rellenan con los valores de `defaults` o con valores generados. Con `override_resource`, `override_data` y `override_module` se sustituye un objeto concreto dentro de un `run`, aunque el proveedor sea real.

| | Pruebas unitarias | Pruebas de integración |
|---|---|---|
| Proveedor | `mock_provider` | Real (o un emulador como Moto) |
| Velocidad | Segundos | Minutos |
| Credenciales y coste | No | Sí |
| Detectan | Errores de lógica: condiciones, bucles, outputs | Errores reales: permisos, cuotas, valores rechazados por la API |

### Ejecutar las pruebas

```console
$ terraform init
$ terraform test
tests/unitarios.tftest.hcl... in progress
  run "valores_por_defecto"... pass
  run "rechaza_nombres_invalidos"... pass
  ...
Success! 7 passed, 0 failed.
$ terraform test -filter=tests/unitarios.tftest.hcl
$ terraform test -verbose          # muestra el plan o el estado de cada run
```

Cuando una aserción falla, Terraform muestra la expresión, el valor esperado y el obtenido:

```text
  run "sin_versionado_no_hay_ciclo_de_vida"... fail

Error: Test assertion failed
  on tests/unitarios.tftest.hcl line 36:
  36:     condition = aws_s3_bucket_versioning.this.versioning_configuration[0].status == "Suspended"
    │ --- actual
    │ +++ expected
    │ - "Enabled"
    │ + "Suspended"

Con versionado = false el estado debería ser Suspended.
```

## Secretos fuera del estado

En el módulo 9 viste el problema: **el estado guarda todos los atributos en claro**, también las contraseñas. `sensitive = true` solo oculta el valor en la salida de la terminal. Terraform ofrece tres herramientas para que el secreto ni siquiera llegue al estado.

**Variables efímeras** (Terraform 1.10). Una variable con `ephemeral = true` puede usarse durante la ejecución, pero no se guarda ni en el plan ni en el estado:

```hcl
variable "token_api" {
  type      = string
  sensitive = true
  ephemeral = true
}
```

**Recursos efímeros** (Terraform 1.10). Un bloque `ephemeral` obtiene o genera un valor en cada ejecución sin guardarlo. Sirve para leer un secreto de un gestor (`ephemeral "aws_secretsmanager_secret_version"`), obtener un token temporal o generar una contraseña:

```hcl
ephemeral "random_password" "db" {
  length = 24
}
```

**Argumentos write-only** (Terraform 1.11). Algunos recursos tienen argumentos que Terraform envía al proveedor pero **nunca guarda**. Suelen terminar en `_wo` y van acompañados de un argumento `_version`:

```hcl
resource "aws_ssm_parameter" "db_password" {
  name             = "/app/db/password"
  type             = "SecureString"
  value_wo         = ephemeral.random_password.db.result
  value_wo_version = 1
}
```

Como Terraform no guarda el valor, no puede saber si ha cambiado. Para enviarlo de nuevo, por ejemplo al rotar la contraseña, incrementa `value_wo_version`.

Un valor efímero solo puede usarse donde no corra el riesgo de quedar guardado: en argumentos write-only, en la configuración de proveedores, en provisioners y bloques `connection`, en locales y en otros valores efímeros. Si intentas asignarlo a un argumento normal, Terraform da un error.

::: tip Que lo gestione la nube
La mejor contraseña es la que Terraform nunca ve. Muchos servicios pueden generar y rotar sus propias credenciales: en RDS, por ejemplo, `manage_master_user_password = true` guarda la contraseña maestra en Secrets Manager sin que pase por Terraform. Y, en cualquier caso, sigue protegiendo el estado con cifrado y control de acceso: puede contener otros datos sensibles.
:::

::: exam
Seguro que aparece: qué hacen `fmt` (y su opción `-check`) y `validate` (y que no consulta APIs), que `sensitive` no evita que el valor se guarde en el estado, y la diferencia entre `validation`, `precondition`, `postcondition` y `check` (este último no bloquea). Repasa también la estructura de un archivo `.tftest.hcl`.
:::

## Laboratorio: código fiable y secretos a salvo

::: lab labs/15-calidad
Corregirás un archivo lleno de problemas con cuatro herramientas, ejecutarás y romperás las pruebas de un módulo, y desplegarás una aplicación cuyos secretos no tocan el estado.
:::

```tree
labs/15-calidad/
├── defectuoso/main.tf          # problemas de formato, sintaxis, estilo y seguridad
├── modulos/bucket/
│   └── tests/                  # pruebas unitarias y de integración
├── app/main.tf                 # check, recurso efímero, write-only
└── solucion/defectuoso/main.tf
```

**1. Formato.**

```console
$ lab go 15
$ cd defectuoso
$ terraform fmt -check -diff
$ terraform fmt
```

Fíjate en que `fmt` también ha cambiado `"${var.entorno}"` por `var.entorno`.

**2. Validación.**

```console
$ terraform init -backend=false
$ terraform validate
Error: Reference to undeclared resource
```

Corrige `aws_s3_bucket.dato` por `aws_s3_bucket.datos` y repite hasta ver *Success!*.

**3. Lint.**

```console
$ tflint
4 issue(s) found:
```

Corrige los avisos: añade `required_version`, restringe la versión del proveedor, da tipo y descripción a `entorno` y elimina la variable que no se usa.

**4. Seguridad.**

```console
$ trivy config .
Tests: 8 (SUCCESSES: 0, FAILURES: 8)
```

Bloquea el acceso público, añade versionado y cifrado al bucket y limita el SSH a una red interna. Para los hallazgos que decidas aceptar, añade un comentario `trivy:ignore` con el motivo. Cuando `trivy config --exit-code 1 .` termine sin error, compara tu versión con `solucion/defectuoso/main.tf`.

**5. Pruebas del módulo.**

```console
$ cd ../modulos/bucket
$ tflint && trivy config .
$ terraform init
$ terraform test
Success! 7 passed, 0 failed.
```

Las pruebas unitarias terminan en segundos; las de integración crean y destruyen un bucket en Moto. Abre `main.tf` y cambia el estado del versionado por `"Enabled"` fijo. Ejecuta `terraform test -filter=tests/unitarios.tftest.hcl` y lee el error. Deshaz el cambio.

**6. Secretos y checks.**

```console
$ cd ../../app
$ export TF_VAR_token_api="tk-$(date +%s)"
$ terraform init && terraform apply
$ aws ssm get-parameter --name /curso-15/api/token --with-decryption --query Parameter.Value
$ terraform state pull | grep -c "$TF_VAR_token_api"
0
$ terraform state show aws_ssm_parameter.db_password
```

El parámetro tiene el valor en SSM, pero el estado solo guarda `has_value_wo = true` y `value_wo_version = 1`. Ahora para la web y planifica:

```console
$ docker stop curso-15-web
$ terraform plan
Warning: Error making request
  with data.http.web, in check "web_responde"
$ docker start curso-15-web
```

El check avisa, pero el plan termina bien. Al acabar, `terraform destroy` (necesita `TF_VAR_token_api` también).

:::: challenge
Añade a `tests/unitarios.tftest.hcl` una prueba que compruebe que, con `dias_retencion = 0`, **no** se crea la regla de ciclo de vida aunque el versionado esté activado, y que el output `tiene_ciclo_de_vida` vale `false`.

::: solution
```hcl
run "retencion_cero_sin_regla" {
  command = apply

  variables {
    dias_retencion = 0
  }

  assert {
    condition     = length(aws_s3_bucket_lifecycle_configuration.this) == 0
    error_message = "Con dias_retencion = 0 no debe crearse la regla."
  }

  assert {
    condition     = output.tiene_ciclo_de_vida == false
    error_message = "El output debería ser false."
  }
}
```

Usa `command = apply` porque, con el proveedor simulado, el apply es instantáneo y los outputs quedan totalmente conocidos. Con `command = plan` también funcionaría en este caso, porque `length()` de un recurso con `count` se conoce durante el plan.
:::
::::

```quiz
? ¿Qué detecta terraform validate?
- Que el nombre de un bucket ya está ocupado en AWS
+ Errores de sintaxis, argumentos inexistentes, tipos incorrectos y referencias a objetos no declarados
- Configuraciones inseguras, como un bucket público
- Diferencias de formato
> validate no consulta ninguna API. Los valores inválidos para el proveedor los detecta TFLint con su ruleset, y los problemas de seguridad, Trivy o Checkov.

? Un bloque check falla durante terraform apply. ¿Qué ocurre?
- El apply se detiene y no se crea nada
- Terraform deshace los cambios
+ El apply termina y muestra un aviso
- El recurso afectado queda tainted
> Los checks expresan comprobaciones continuas que no bloquean. Para bloquear se usan validation, precondition y postcondition.

? En un archivo .tftest.hcl, ¿qué hace expect_failures = [var.nombre]?
- Ignora los errores de la variable nombre
+ Hace que el run pase solo si falla la validación de var.nombre
- Marca la variable como opcional
- Repite el run hasta que la variable sea válida
> Es la forma de probar que las validaciones rechazan los valores incorrectos.

? ¿Qué ocurre con los recursos creados por runs con command = apply al terminar un archivo de pruebas?
- Quedan desplegados hasta que ejecutes terraform destroy
+ Terraform los destruye automáticamente
- Se guardan en terraform.tfstate
- Se mueven al workspace default
> Las pruebas son autocontenidas: crean, comprueban y destruyen.

? Marcas una variable con sensitive = true. ¿Qué consigues?
+ Que no se muestre en la salida de plan y apply, aunque se sigue guardando en el estado
- Que no se guarde en el estado
- Que se cifre en el estado
- Que no aparezca en los logs del proveedor
> Para que un valor no llegue al estado se usan variables y recursos efímeros y argumentos write-only.

? Usas password_wo en un recurso y quieres cambiar la contraseña. ¿Qué debes hacer además de cambiar el valor?
- Nada, Terraform detecta el cambio
- Ejecutar terraform apply -replace
+ Incrementar el argumento password_wo_version
- Borrar el recurso del estado
> Terraform no guarda los valores write-only, así que no puede compararlos. El argumento _version indica cuándo enviarlo de nuevo.

? ¿Qué aportan los proveedores simulados (mock_provider) en terraform test?
- Permiten aplicar en producción sin riesgo
+ Ejecutar pruebas de la lógica del módulo sin llamar a ninguna API ni necesitar credenciales
- Generan la documentación del módulo
- Sustituyen a las pruebas de integración
> Son rápidos y gratuitos, pero no detectan errores que solo da la API real. Lo ideal es combinar ambos tipos.
```
