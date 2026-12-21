---
title: Módulos
short: Módulos
stage: estado
duration: 80
lab: 11-modulos
summary: Empaquetar infraestructura en módulos reutilizables, diseñar buenas interfaces, consumir módulos del Registry y de Git, y versionarlos para que otros equipos puedan confiar en ellos.
objectives:
  - Crear un módulo con una interfaz clara de variables y outputs
  - Llamar a módulos locales, del Registry y de Git, con count, for_each y versiones
  - Pasar configuraciones de providers a los módulos
  - Aplicar criterios de diseño y versionado propios de un equipo de plataforma
---

Cuando tu equipo despliega su décimo bucket "con cifrado, versionado y sin acceso público", copiar y pegar los cuatro recursos deja de ser una opción: alguien olvidará el cifrado en el undécimo. Los **módulos** son la unidad de reutilización de Terraform: empaquetan un conjunto de recursos detrás de una interfaz de entradas y salidas, igual que una función o una librería en programación.

## Qué es un módulo

Un módulo es **una carpeta con archivos `.tf`**. Ya llevas diez módulos usándolos sin saberlo: cada proyecto es el **módulo raíz** (*root module*). Cuando un módulo llama a otro con un bloque `module`, este pasa a ser un **módulo hijo** (*child module*).

```mermaid
flowchart TB
  R["Módulo raíz<br/>labs/11-modulos"] --> B["module.blog<br/>sitio-web"]
  R --> S["module.sitios[docs] y [estado]<br/>sitio-web"]
  R --> A["module.assets<br/>bucket-seguro"]
  R --> P["module.publico<br/>Registry: s3-bucket"]
  B --> B1["docker_image.this<br/>docker_container.this"]
  A --> A1["aws_s3_bucket.this<br/>versioning · cifrado · acceso público"]
```

Un módulo bien diseñado **encapsula decisiones**: quien lo usa dice *qué* quiere (un bucket llamado X) y el módulo garantiza *cómo* se hace (con las buenas prácticas de la empresa).

## Estructura de un módulo

La estructura estándar, la que esperan las herramientas y el Registry, es esta:

```tree
modulos/bucket-seguro/
├── main.tf          # recursos
├── variables.tf     # entradas: la interfaz pública
├── outputs.tf       # salidas: lo que el módulo expone
├── versions.tf      # required_providers con versiones mínimas
├── README.md        # documentación (puede generarla terraform-docs)
└── examples/        # ejemplos de uso (opcional, muy recomendable)
```

Dentro de un módulo:

- **No configures providers** (no escribas bloques `provider`). Declara qué providers necesitas en `required_providers` y deja que los configure quien lo llama. Un módulo con su propio bloque `provider` no se puede usar con `count`, `for_each` ni `depends_on`.
- **Restringe versiones con un mínimo** (`>= 6.0`), como viste en el módulo 04.
- Usa **`path.module`** para cualquier archivo que el módulo lleve dentro (plantillas, scripts).

## Llamar a un módulo

```hcl
module "assets" {
  source = "./modulos/bucket-seguro"   # dónde está el módulo

  nombre     = "curso-11-assets"       # sus variables de entrada
  versionado = true
}
```

El bloque `module` tiene:

- **`source`** (obligatorio): dónde encontrar el código.
- **`version`**: restricción de versión, solo para módulos del Registry.
- **Argumentos** con el nombre de cada variable del módulo. Las variables sin `default` son obligatorias.
- **Meta-argumentos**: `count`, `for_each`, `depends_on` y `providers`.

Cada vez que añades o cambias un `source` hay que ejecutar **`terraform init`**, que descarga el módulo en `.terraform/modules`.

### Usar las salidas

Desde fuera, **solo se ven los outputs** del módulo, con `module.<NOMBRE>.<OUTPUT>`:

```hcl
output "buckets" {
  value = [module.assets.arn, module.backups.arn]
}
```

No puedes acceder a los recursos internos de un módulo (`module.assets.aws_s3_bucket.this.arn` no es válido en una expresión). Si quien lo usa necesita un valor, el módulo debe exponerlo como output. Esta encapsulación es lo que permite cambiar el interior del módulo sin romper a quien lo usa.

### Módulos con count y for_each

Los módulos admiten `count` y `for_each` igual que los recursos. Las instancias se direccionan `module.sitios["docs"]` y sus recursos internos `module.sitios["docs"].docker_container.this`:

```hcl
module "sitios" {
  source   = "./modulos/sitio-web"
  for_each = var.sitios

  nombre = each.key
  puerto = each.value.puerto
  titulo = each.value.titulo
}

output "urls" {
  value = { for nombre, m in module.sitios : nombre => m.url }
}
```

### Pasar providers a un módulo

Por defecto, un módulo hijo **hereda las configuraciones por defecto** (sin alias) de los providers de su padre. Para usar una configuración con alias, pásala explícitamente con `providers`:

```hcl
provider "aws" {
  alias  = "europa"
  region = "eu-west-1"
}

module "replica" {
  source = "./modulos/bucket-seguro"
  nombre = "replica-europa"

  providers = {
    aws = aws.europa     # dentro del módulo, "aws" será la configuración europea
  }
}
```

Si un módulo necesita **dos** configuraciones del mismo provider (por ejemplo, para replicar entre regiones), las declara con `configuration_aliases` en su `required_providers`, y quien lo llama le pasa ambas.

## Fuentes de módulos

| Fuente | Ejemplo de `source` |
|---|---|
| Ruta local | `"./modulos/red"` o `"../compartidos/red"` |
| Terraform Registry | `"terraform-aws-modules/vpc/aws"` (con `version`) |
| Registro privado | `"app.terraform.io/mi-org/red/aws"` |
| GitHub | `"github.com/mi-org/terraform-modulos//red?ref=v1.4.0"` |
| Git genérico | `"git::https://git.empresa.com/infra/modulos.git//red?ref=v1.4.0"` |
| Git por SSH | `"git::ssh://git@github.com/mi-org/modulos.git//red?ref=v1.4.0"` |
| HTTP, S3, GCS | `"s3::https://s3.amazonaws.com/bucket/modulos/red.zip"` |

Dos detalles de la sintaxis:

- La doble barra **`//`** separa el repositorio de la **subcarpeta** donde está el módulo.
- **`?ref=`** fija una etiqueta, rama o commit. Sin él, se usa la rama por defecto, que puede cambiar en cualquier momento. **Fija siempre una etiqueta** o un commit.

El argumento `version` **solo funciona con registros** (público o privado). Para Git, la versión es el `ref`.

### Módulos del Terraform Registry

El [Registry público](https://registry.terraform.io/browse/modules) tiene miles de módulos. Algunos, como la colección `terraform-aws-modules`, son estándares de facto con millones de descargas:

```hcl
module "publico" {
  source  = "terraform-aws-modules/s3-bucket/aws"
  version = "~> 5.0"

  bucket = "curso-11-registro"
  versioning = {
    enabled = true
  }
}
```

La dirección tiene tres partes: `NAMESPACE/NOMBRE/PROVIDER`. Antes de adoptar un módulo público revisa su código, su mantenimiento (frecuencia de versiones, issues abiertos), su licencia y qué recursos crea realmente con `terraform plan`. Un módulo público es código de terceros que se ejecutará con tus credenciales.

## Diseñar buenos módulos

Escribir un módulo es fácil; escribir uno que otros equipos quieran usar durante años no tanto. Estos principios vienen de equipos de plataforma con experiencia:

- **Una responsabilidad clara.** "Bucket seguro", "red de tres capas", "servicio web". Un módulo que lo hace todo no lo puede reutilizar nadie.
- **Ni demasiado fino ni demasiado grueso.** Envolver un solo recurso sin añadir decisiones (un módulo `s3-bucket` que solo pasa variables al recurso) no aporta nada. El valor está en las **decisiones que el módulo toma** por ti.
- **Interfaz mínima y con buenos valores por defecto.** Cada variable es un compromiso de compatibilidad. Expón lo que de verdad varía entre usos.
- **Valida las entradas** con `validation` para fallar pronto y con mensajes claros.
- **Expón outputs generosos**: IDs, ARNs, nombres. Quien use el módulo los necesitará para conectarlo con otras cosas.
- **Composición antes que anidamiento.** Prefiere módulos planos que el módulo raíz conecta entre sí (la salida de `red` alimenta la entrada de `servicio`) antes que módulos que llaman a módulos que llaman a módulos.
- **Documenta**: descripción en cada variable y output, un README con ejemplos. Herramientas como `terraform-docs` generan las tablas de entradas y salidas automáticamente.

```console
$ terraform-docs markdown table modulos/bucket-seguro > modulos/bucket-seguro/README.md
```

## Versionar módulos

Un módulo compartido evoluciona, y quien lo usa necesita actualizarse a su ritmo. Usa **versionado semántico** con etiquetas de Git (`v1.4.0`):

| Cambio | Versión | Ejemplos |
|---|---|---|
| Rompe compatibilidad | MAYOR (`v2.0.0`) | Renombrar una variable, eliminar un output, cambiar una dirección interna sin `moved` |
| Añade funcionalidad compatible | MENOR (`v1.5.0`) | Nueva variable opcional, nuevo output |
| Corrige errores | PARCHE (`v1.4.1`) | Arreglar una validación, documentación |

Dentro de un módulo, **renombrar un recurso** cambia su dirección y provocaría que todos los usuarios destruyeran y recrearan ese recurso. Los bloques `moved` dentro del propio módulo (módulo 13) evitan ese cambio incompatible.

::: tip Monorepo o un repositorio por módulo
Un repositorio por módulo permite versionar cada uno de forma independiente, que es lo que espera el Registry (los repositorios se llaman `terraform-<PROVIDER>-<NOMBRE>`). Un monorepo con todos los módulos es más sencillo de mantener, pero todos comparten la misma etiqueta de versión. Ambos son válidos; lo importante es fijar versiones al consumirlos.
:::

::: exam
Muy preguntado: que el módulo raíz es la carpeta donde ejecutas Terraform, cómo se accede a valores de un módulo (`module.<nombre>.<output>`, solo outputs), que hay que ejecutar `init` al añadir un módulo, que `version` solo aplica a módulos de registro, la sintaxis `//` y `?ref=` de Git, y que los módulos hijos heredan los providers por defecto.
:::

## Laboratorio: tus propios módulos

::: lab labs/11-modulos
Dos módulos propios (una web nginx y un bucket seguro) llamados de varias formas, más un módulo público del Registry.
:::

```tree
labs/11-modulos/
├── main.tf                 # llamadas a los módulos locales
├── registro.tf             # módulo público del Registry
├── outputs.tf
└── modulos/
    ├── sitio-web/          # docker_image + docker_container
    └── bucket-seguro/      # bucket + versionado + cifrado + acceso público
```

**1. Lee los módulos.** Abre `modulos/sitio-web` y `modulos/bucket-seguro`. Fíjate en que no tienen bloques `provider`, en las restricciones `>=` y en los nombres `this`.

**2. Inicializa.** `init` copia las referencias a los módulos locales y **descarga** el módulo público:

```console
$ lab go 11
$ terraform init
Initializing modules...
- blog in modulos/sitio-web
- sitios in modulos/sitio-web
- assets in modulos/bucket-seguro
- backups in modulos/bucket-seguro
Downloading registry.terraform.io/terraform-aws-modules/s3-bucket/aws 5.18.0 for publico...
$ cat .terraform/modules/modules.json | jq '.Modules[] | {Key, Source}'
```

**3. Aplica y explora las direcciones.**

```console
$ terraform apply
$ terraform state list
module.assets.aws_s3_bucket.this
module.blog.docker_container.this
module.sitios["docs"].docker_container.this
module.publico.aws_s3_bucket.this[0]
...
```

Abre **http://localhost:8088**, **:8089** y **:8090**. Observa que el módulo público usa `count` internamente (`this[0]`).

**4. Añade un sitio sin tocar el módulo.**

```console
$ terraform apply -var 'sitios={docs={puerto=8089,titulo="Docs"},estado={puerto=8090,titulo="Estado"},blog2={puerto=8091,titulo="Blog 2"}}'
```

**5. Comprueba la validación del módulo.** En `main.tf`, cambia el nombre del módulo `blog` a `"Blog"` y ejecuta `terraform plan`: la validación del módulo protege a quien lo usa. Restáuralo.

**6. Genera su documentación.**

```console
$ terraform-docs markdown table modulos/sitio-web
```

**7. Destruye.**

```console
$ terraform destroy
```

:::: challenge
Añade al módulo `sitio-web` una variable opcional `pie` (string, por defecto `null`) que, si tiene valor, se muestre al final de la página. Después, desde el módulo raíz, haz que el sitio `blog` muestre en su pie el ARN del bucket `assets`. Esto es **composición**: la salida de un módulo alimenta la entrada de otro.

::: solution
En el módulo:

```hcl title="modulos/sitio-web/variables.tf"
variable "pie" {
  description = "Texto opcional para el pie de la página"
  type        = string
  default     = null
}
```

En `main.tf` del módulo, pasa `pie = var.pie` a `templatefile`, y en la plantilla:

```text
%{ if pie != null }<footer>${pie}</footer>%{ endif }
```

En la raíz:

```hcl
module "blog" {
  source = "./modulos/sitio-web"
  # ...
  pie = "Assets en ${module.assets.arn}"
}
```

Terraform deduce que `module.blog` depende de `module.assets` y crea el bucket primero. Como la variable tiene `default = null`, las demás llamadas al módulo siguen funcionando sin cambios: es una mejora **compatible** (versión MENOR).
:::
::::

```quiz
? ¿Qué es el módulo raíz?
- El primer módulo que se descarga del Registry
+ El conjunto de archivos .tf de la carpeta donde ejecutas los comandos de Terraform
- Un módulo especial llamado root.tf
- El módulo con más recursos
> Toda configuración es un módulo; el raíz es el de la carpeta de trabajo, y los que llama son módulos hijos.

? Un módulo hijo crea aws_s3_bucket.this. ¿Cómo obtienes su ARN desde el módulo raíz?
- module.assets.aws_s3_bucket.this.arn
- aws_s3_bucket.this.arn
+ Exponiéndolo como output en el módulo y usando module.assets.<nombre_del_output>
- data.module.assets.arn
> Desde fuera solo son visibles los outputs del módulo.

? ¿Qué hace la doble barra en source = "git::https://ejemplo.com/modulos.git//red?ref=v1.2.0"?
+ Separa el repositorio de la subcarpeta donde está el módulo
- Indica que la conexión es segura
- Es un comentario
- Indica la rama principal
> // marca la subcarpeta dentro del repositorio; ?ref= fija la etiqueta, rama o commit.

? ¿Con qué fuentes de módulos funciona el argumento version?
- Con todas
- Solo con rutas locales
+ Solo con registros de módulos (el Terraform Registry o un registro privado)
- Solo con repositorios Git
> Para Git, la versión se fija con ?ref=. Las rutas locales no se versionan.

? Has añadido un bloque module nuevo y ejecutas terraform plan. Terraform dice "Module not installed". ¿Por qué?
- El módulo tiene errores de sintaxis
+ Falta ejecutar terraform init para instalar el módulo
- Los módulos solo funcionan con HCP Terraform
- Hay que ejecutar terraform get -update en cada plan
> init descarga e instala los módulos en .terraform/modules. Es necesario cada vez que añades o cambias un source.

? ¿Por qué un módulo reutilizable no debería contener bloques provider?
- Porque Terraform no lo permite
+ Porque la configuración del provider debe decidirla quien lo usa, y un módulo con provider propio no admite count, for_each ni depends_on
- Porque los providers solo funcionan en el módulo raíz
- Porque aumenta el tamaño del estado
> El módulo declara qué providers necesita (required_providers) y hereda o recibe la configuración de quien lo llama.

? Un módulo necesita usar el provider aws con alias europa del módulo raíz. ¿Cómo se lo pasas?
- provider = aws.europa dentro del bloque module
+ providers = { aws = aws.europa } en el bloque module
- alias = "europa" dentro del módulo
- No se puede: los módulos solo usan la configuración por defecto
> El meta-argumento providers mapea los nombres de provider del módulo a configuraciones del llamante.
```
