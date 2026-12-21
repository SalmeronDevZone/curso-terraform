---
title: Importar y refactorizar
short: Refactorizar
stage: profesional
duration: 60
lab: 13-refactorizacion
summary: Traer a Terraform infraestructura que ya existe y reorganizar el código sin destruir nada, con los bloques import, moved y removed.
objectives:
  - Importar recursos existentes con bloques import y con terraform import
  - Generar configuración automáticamente y revisarla antes de usarla
  - Renombrar recursos y moverlos a módulos con bloques moved
  - Dejar de gestionar un recurso sin destruirlo con bloques removed
  - Usar -replace y -target sabiendo cuándo están justificados
---

Ningún proyecto empieza en blanco ni se queda igual para siempre. Casi siempre hay recursos creados a mano desde la consola, scripts antiguos o herramientas anteriores, y el código que hoy está bien organizado mañana necesitará otros nombres o nuevos módulos. Este módulo trata de dos operaciones delicadas: **traer a Terraform lo que ya existe** y **reorganizar el código sin que Terraform destruya y recree la infraestructura**.

## Por qué es delicado

Terraform identifica cada objeto real por su **dirección** en el estado (`aws_s3_bucket.logs`, `module.red.aws_vpc.this`). Si cambias la dirección en el código sin decírselo, Terraform entiende que has borrado un recurso y creado otro:

```plan
  # aws_s3_bucket.b1 will be destroyed
  # (because aws_s3_bucket.b1 is not in configuration)
  - resource "aws_s3_bucket" "b1" {
      - bucket = "curso-13-facturas" -> null
    }

  # aws_s3_bucket.facturas will be created
  + resource "aws_s3_bucket" "facturas" {
      + bucket = "curso-13-facturas"
    }

Plan: 1 to add, 0 to change, 1 to destroy.
```

En un bucket con datos o en una base de datos, ese plan es un desastre. La regla de oro de este módulo: **un refactor correcto termina en `0 to add, 0 to change, 0 to destroy`**.

## Importar recursos existentes

Importar es **añadir al estado** un objeto que ya existe en el proveedor, enlazándolo con un bloque `resource` de tu código. Terraform no lo crea ni lo modifica: a partir de ese momento, simplemente lo gestiona.

### El bloque import

Desde Terraform 1.5, la forma recomendada es declarativa: un bloque `import` que se revisa en el plan como cualquier otro cambio.

```hcl title="main.tf"
import {
  to = aws_s3_bucket.legado
  id = "curso-13-legado"
}

resource "aws_s3_bucket" "legado" {
  bucket = "curso-13-legado"
}
```

- `to` es la dirección del recurso en tu código.
- `id` es el identificador del objeto en el proveedor. Su formato depende del tipo de recurso: el nombre de un bucket, el ID de una VPC, el ARN de un rol… La sección *Import* de la documentación de cada recurso en el Registry lo indica.

```plan
  # aws_s3_bucket.legado will be imported
    resource "aws_s3_bucket" "legado" {
        arn    = "arn:aws:s3:::curso-13-legado"
        bucket = "curso-13-legado"
        ...
    }

Plan: 1 to import, 0 to add, 0 to change, 0 to destroy.
```

Si el plan muestra cambios además del import, tu bloque `resource` no coincide con la realidad: ajústalo hasta que solo quede el import (o hasta que los cambios sean los que de verdad quieres). Tras el `apply`, el bloque `import` ya no hace nada y puedes borrarlo o dejarlo como registro.

::: tip Importar muchos recursos
Los bloques `import` admiten `for_each`, lo que permite importar una lista de objetos con un solo bloque:

```hcl
locals {
  buckets = ["logs", "backups", "assets"]
}

import {
  for_each = toset(local.buckets)
  to       = aws_s3_bucket.this[each.key]
  id       = "empresa-${each.key}"
}
```
:::

### Generar la configuración

Escribir a mano el bloque `resource` de un objeto complejo es tedioso. Terraform puede generarlo por ti a partir de los bloques `import` cuyo destino aún no existe en el código:

```console
$ terraform plan -generate-config-out=generado.tf
```

El resultado es un **punto de partida**, no código terminado. Incluye todos los atributos, también los calculados (`arn`, `id`), los vacíos y los valores por defecto, y a veces combinaciones que el propio proveedor rechaza:

```hcl title="generado.tf (fragmento)"
resource "aws_dynamodb_table" "sesiones" {
  arn            = "arn:aws:dynamodb:us-east-1:123456789012:table/curso-13-sesiones"
  billing_mode   = "PAY_PER_REQUEST"
  hash_key       = "id"
  id             = "curso-13-sesiones"
  name           = "curso-13-sesiones"
  read_capacity  = 0
  stream_arn     = ""
  ...
}
```

Hay que limpiarlo: quitar los atributos calculados y los que tienen valores vacíos o por defecto, sustituir valores fijos por referencias y variables, y moverlo al archivo que le corresponda. Sabrás que has terminado cuando el plan muestre solo el import.

::: warning La generación de configuración es experimental
Terraform lo indica con un aviso, y la calidad del resultado depende de cada proveedor. Revisa siempre el archivo generado antes de incorporarlo.
:::

### El comando terraform import

Es la forma clásica e imperativa: escribes el bloque `resource` y ejecutas el comando, que **modifica el estado inmediatamente**, sin plan previo.

```console
$ terraform import docker_network.legado 7f3c9a...
docker_network.legado: Import prepared!
Import successful!
```

Sigue siendo útil para importaciones puntuales, pero el bloque `import` es preferible: se revisa en el plan, se aprueba en un *pull request* y funciona igual en el pipeline.

| | Bloque `import` | `terraform import` |
|---|---|---|
| Estilo | Declarativo, en el código | Imperativo, en la terminal |
| Se ve en el plan | Sí | No: escribe el estado directamente |
| Varios recursos | Sí, con `for_each` | Uno por comando |
| Generación de configuración | Sí (`-generate-config-out`) | No |

### Cuando importar no basta

Importar exige que el proveedor sepa leer **todos** los atributos del objeto, y no siempre es así. Con algunos recursos, el plan posterior al import muestra una **sustitución**:

```plan
  # docker_container.legado must be replaced
  # (imported from "0583e74da825...")
  # Warning: this will destroy the imported resource
-/+ resource "docker_container" "legado" {
      + ports { # forces replacement
```

Ese aviso significa que, si aplicas, Terraform destruirá el objeto que acabas de importar. Antes de aplicar cualquier import, lee el plan. Si aparece una sustitución inevitable, la alternativa es planificar una **migración** (crear el recurso nuevo con Terraform y retirar el antiguo de forma controlada).

::: deep Descubrir recursos en bloque con terraform query
Desde Terraform 1.14, los archivos `.tfquery.hcl` permiten **buscar** recursos existentes con bloques `list`, sin saber sus identificadores de antemano:

```hcl title="buscar.tfquery.hcl"
list "aws_s3_bucket" "todos" {
  provider = aws
}
```

```console
$ terraform query
list.aws_s3_bucket.todos   bucket=curso-13-legado,region=us-east-1   curso-13-legado
$ terraform query -generate-config-out=descubiertos.tf
```

La segunda orden escribe el bloque `resource` **y** el bloque `import` de cada objeto encontrado. Estos bloques identifican el objeto con `identity`, una alternativa estructurada al `id`. Solo funciona con los tipos de recurso para los que el proveedor implementa búsquedas, y la lista crece con cada versión.
:::

## Reorganizar con moved

En el módulo 8 usaste `moved` para pasar de `count` a `for_each`. El mismo bloque sirve para cualquier cambio de dirección:

```hcl
# Renombrar un recurso
moved {
  from = aws_s3_bucket.b1
  to   = aws_s3_bucket.facturas
}

# Meter un recurso en un módulo
moved {
  from = aws_s3_bucket.facturas
  to   = module.facturas.aws_s3_bucket.this
}

# Renombrar un módulo entero (mueve todos sus recursos)
moved {
  from = module.almacen
  to   = module.facturas
}
```

```plan
  # aws_s3_bucket.b1 has moved to module.facturas.aws_s3_bucket.this
    resource "aws_s3_bucket" "this" {
        id = "curso-13-facturas"
        # (15 unchanged attributes hidden)
    }

Plan: 0 to add, 0 to change, 0 to destroy.
```

Fíjate en que los dos primeros bloques forman una **cadena**: `b1 → facturas → module.facturas…`. Terraform la sigue entera, así que cualquier estado, esté en el paso que esté, llega al destino final. Por eso no se borran los `moved` antiguos al añadir uno nuevo.

::: note ¿Cuándo borrar un moved?
Cuando estés seguro de que **todos** los estados que usan ese código ya se han aplicado con él. En un módulo raíz propio puede ser tras el siguiente `apply`. En un módulo que publicas y que usan otros equipos, conviene mantenerlos durante varias versiones, porque no sabes cuándo actualizará cada uno.
:::

`moved` también admite cambiar de **tipo** de recurso cuando el proveedor lo soporta. El ejemplo clásico es migrar de `null_resource` a `terraform_data`, que verás en el módulo siguiente.

## Dejar de gestionar con removed

A veces quieres que Terraform **olvide** un recurso sin destruirlo: lo vas a gestionar desde otro estado, lo transfieres a otro equipo o simplemente debe quedar fuera de Terraform. Desde la versión 1.7 existe el bloque `removed`:

```hcl
removed {
  from = aws_s3_bucket.tmp

  lifecycle {
    destroy = false
  }
}
```

Se borra el bloque `resource` y se añade el `removed`. El plan lo muestra con claridad:

```plan
  # aws_s3_bucket.tmp will no longer be managed by Terraform, but will not be destroyed
  # (destroy = false is set in the configuration)

Plan: 0 to add, 0 to change, 0 to destroy.

Warning: Some objects will no longer be managed by Terraform
```

Es el equivalente declarativo de `terraform state rm`: se revisa en el plan y queda registrado en Git. Si un recurso aparece en un `removed` con `destroy = true` (o sin `lifecycle`), Terraform lo destruye: es lo mismo que borrar su bloque `resource`, pero dejándolo explícito.

## Forzar y acotar: -replace y -target

**`-replace`** fuerza la sustitución de un recurso aunque su configuración no haya cambiado. Sirve para un contenedor o una instancia que se ha degradado:

```console
$ terraform apply -replace=docker_container.web
  # docker_container.web will be replaced, as requested
Plan: 1 to add, 0 to change, 1 to destroy.
```

Sustituye al antiguo `terraform taint`, que está obsoleto: `-replace` hace lo mismo, pero dentro de un plan que puedes revisar.

**`-target`** limita el plan a ciertos recursos y a sus dependencias:

```console
$ terraform plan -target=module.facturas
Warning: Resource targeting is in effect
```

El aviso que lo acompaña es serio: con `-target`, Terraform no ve el resto de la configuración y el estado puede quedar desalineado con el código. Úsalo para **salir de un apuro** (recuperarte de un error parcial o romper una dependencia circular durante una migración), nunca como forma habitual de trabajar. Si te encuentras usándolo a menudo, tu estado es demasiado grande y conviene dividirlo.

## Un método para refactorizar

1. Parte de un estado limpio: `terraform plan` debe decir *No changes*.
2. Haz **un** cambio de estructura cada vez (renombrar, mover a un módulo…), acompañado de su bloque `moved` o `removed`.
3. Ejecuta `terraform plan` y exige `0 to add, 0 to change, 0 to destroy`. Cualquier otra cosa indica un error en el refactor.
4. Aplica, haz *commit* y pasa al siguiente cambio.

::: exam
Pregunta frecuente: diferencias entre el bloque `import` y `terraform import`, que importar **no genera código** salvo con `-generate-config-out`, la sintaxis de `moved` y `removed`, que `-replace` sustituye a `taint`, y los riesgos de `-target`. También que, tras un import, el plan debería quedar sin cambios.
:::

## Laboratorio: heredar y reorganizar

::: lab labs/13-refactorizacion
En la primera parte importarás recursos creados a mano. En la segunda, reorganizarás una configuración con nombres poco descriptivos sin destruir nada.
:::

```tree
labs/13-refactorizacion/
├── 01-importar/
│   ├── preparar.sh       # crea recursos fuera de Terraform
│   ├── main.tf           # pasos 1 a 3, guiados con comentarios
│   └── limpiar.sh
└── 02-mover/
    ├── main.tf           # configuración que vas a reorganizar
    ├── modulos/almacen/  # módulo de destino
    ├── solucion/main.tf
    └── limpiar.sh
```

**1. Crea la infraestructura heredada.**

```console
$ lab go 13
$ cd 01-importar
$ ./preparar.sh
$ aws s3 ls && docker ps --filter name=curso-13
```

Un bucket con un archivo, una tabla de DynamoDB, una red y un contenedor. Ninguno está en un estado de Terraform.

**2. Importa el bucket con un bloque import.**

```console
$ terraform init
$ terraform plan
Plan: 1 to import, 0 to add, 0 to change, 0 to destroy.
```

**3. Genera la configuración de la tabla.** Descomenta el bloque `import` del paso 2 en `main.tf` y ejecuta:

```console
$ terraform plan -generate-config-out=generado.tf
```

Obtendrás `generado.tf` y varios errores (*Value for unconfigurable attribute*, *expected … to be in the range*). Abre el archivo y déjalo solo con `name`, `billing_mode`, `hash_key` y el bloque `attribute`. Repite `terraform plan` hasta ver `2 to import, 0 to add, 0 to change, 0 to destroy`.

**4. Importa la red con el comando clásico.** Descomenta el recurso `docker_network.legado` del paso 3 y ejecuta:

```console
$ terraform import docker_network.legado $(docker network inspect -f '{{.Id}}' curso-13-red)
$ terraform state list
```

La red ya está en el estado, sin plan ni confirmación. Ahora aplica los imports pendientes y comprueba que no queda nada por hacer:

```console
$ terraform apply
Apply complete! Resources: 2 imported, 0 added, 0 changed, 0 destroyed.
$ terraform plan
No changes. Your infrastructure matches the configuration.
```

**5. Intenta importar el contenedor (y no apliques).** Añade al final de `main.tf`:

```hcl
import {
  to = docker_container.legado
  id = "PEGA_AQUI_EL_ID"   # docker inspect -f '{{.Id}}' curso-13-legado
}
```

Ejecuta `terraform plan -generate-config-out=contenedor.tf`. Verás `must be replaced` y *Warning: this will destroy the imported resource*: el proveedor de Docker no lee los puertos ni las etiquetas del contenedor, así que siempre querría recrearlo. **No apliques.** Borra el bloque `import` y el archivo `contenedor.tf`.

**6. Limpia la primera parte.**

```console
$ terraform destroy
Error: deleting S3 Bucket (curso-13-legado): ... BucketNotEmpty
$ ./limpiar.sh
```

El `destroy` falla porque el bucket contiene `leeme.txt`: importar el bucket no importa su contenido, y Terraform no borra datos que no conoce. `limpiar.sh` vacía el bucket y elimina el resto.

**7. Reorganiza sin destruir.** En la segunda parte, despliega la configuración original:

```console
$ cd ../02-mover
$ terraform init && terraform apply
```

Ahora modifica `main.tf` para que:

1. `aws_s3_bucket.b1` y su `public_access_block` pasen a ser `module.facturas`, que llama a `./modulos/almacen` con `nombre = "curso-13-facturas"`.
2. Terraform deje de gestionar `aws_s3_bucket.tmp` sin borrarlo.

Después de cada cambio, ejecuta `terraform init` (si añadiste el módulo) y `terraform plan`, y no apliques hasta ver `0 to add, 0 to change, 0 to destroy`. Si te atascas, compara con `solucion/main.tf`.

```console
$ terraform apply
$ aws s3 ls | grep curso-13      # curso-13-temporal sigue existiendo
$ terraform state list           # pero ya no está en el estado
```

**8. Prueba -replace y -target.**

```console
$ terraform plan -replace=docker_container.web
$ terraform plan -target=module.facturas
```

Para terminar, ejecuta `./limpiar.sh`: destruye lo gestionado y borra también el bucket que Terraform ya no conoce.

:::: challenge
Sin mirar la consola de AWS ni usar la CLI de `aws`, descubre con `terraform query` todos los buckets que existen en la cuenta y genera su configuración. Hazlo antes del paso 6 de la primera parte, cuando aún existe `curso-13-legado`.

::: solution
Crea un archivo `buscar.tfquery.hcl` en `01-importar`:

```hcl title="buscar.tfquery.hcl"
list "aws_s3_bucket" "todos" {
  provider = aws
}
```

```console
$ terraform query
$ terraform query -generate-config-out=descubiertos.tf
$ cat descubiertos.tf
```

Por cada bucket, `descubiertos.tf` contiene un bloque `resource` y un bloque `import` con `identity`. Como en el paso 3, el código generado da errores al ejecutar `plan` y hay que limpiarlo.

Hay una trampa más peligrosa: `curso-13-legado` ya está gestionado como `aws_s3_bucket.legado`, y aun así `terraform query` lo propone de nuevo como `aws_s3_bucket.todos_0`. Si limpias ese bloque, **Terraform no se queja**: el plan muestra `1 to import` y acabarías con dos direcciones gestionando el mismo bucket, de modo que un cambio o un `destroy` en una afectaría a la otra. Revisa siempre que lo descubierto no esté ya en tu estado (`terraform state list`). Borra `descubiertos.tf` y `buscar.tfquery.hcl` antes de seguir con el laboratorio.
:::
::::

```quiz
? Añades un bloque import con su bloque resource y el plan muestra "1 to import, 1 to change". ¿Qué significa?
- Que el import ha fallado
+ Que tu bloque resource no coincide con el objeto real; al aplicar, Terraform lo importará y además lo modificará
- Que hay que ejecutar terraform import además del bloque
- Que el recurso se destruirá y recreará
> El objetivo habitual es ajustar el código hasta que solo quede el import, salvo que el cambio sea intencionado.

? ¿Qué hace terraform plan -generate-config-out=generado.tf?
- Genera bloques import para todos los recursos de la cuenta
+ Escribe bloques resource para los bloques import cuyo destino no existe aún en el código
- Exporta el estado en formato HCL
- Genera la documentación del módulo
> El resultado es un punto de partida que hay que revisar y limpiar. Para descubrir recursos sin conocer su ID existe terraform query.

? Renombras aws_s3_bucket.b1 a aws_s3_bucket.facturas sin añadir nada más. ¿Qué propone el plan?
- Nada: Terraform detecta el cambio de nombre
- Un cambio in-place
+ Destruir b1 y crear facturas
- Un error de validación
> Terraform identifica los objetos por su dirección. Sin un bloque moved, un cambio de dirección equivale a borrar y crear.

? Quieres que Terraform deje de gestionar un bucket sin borrarlo y que el cambio pase por revisión en un pull request. ¿Qué usas?
- terraform state rm
- terraform destroy -target
+ Un bloque removed con lifecycle { destroy = false }
- Un bloque moved hacia null
> removed es la alternativa declarativa a terraform state rm: se ve en el plan y queda en Git.

? ¿Qué comando sustituye al obsoleto terraform taint?
- terraform apply -refresh-only
+ terraform apply -replace=DIRECCION
- terraform state rm DIRECCION
- terraform import DIRECCION
> -replace fuerza la sustitución dentro de un plan revisable, en lugar de marcar el estado de antemano.

? ¿Cuál es el uso adecuado de -target?
- Aplicar siempre solo los recursos que has cambiado, para ir más rápido
+ Salir de situaciones excepcionales, como recuperarse de un fallo parcial
- Dividir el estado en varios archivos
- Importar recursos
> Terraform avisa de que el resultado puede quedar incompleto. Usarlo a menudo indica que el estado es demasiado grande.

? Tras importar un recurso, el plan muestra "must be replaced" y "this will destroy the imported resource". ¿Qué haces?
- Aplicar: es normal tras un import
+ No aplicar: el proveedor no lee todos los atributos; ajusta el código o planifica una migración controlada
- Ejecutar terraform import otra vez
- Añadir -target al apply
> Aplicar destruiría el objeto que querías conservar. Leer el plan antes de aplicar un import es obligatorio.
```
