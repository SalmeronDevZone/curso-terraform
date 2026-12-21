---
title: El lenguaje HCL
short: El lenguaje HCL
stage: fundamentos
duration: 60
lab: 03-hcl
summary: La sintaxis de HCL, sus tipos de datos, las cadenas con interpolación y plantillas, las referencias entre bloques y las herramientas para escribir código limpio.
objectives:
  - Reconocer argumentos, bloques, etiquetas y expresiones en cualquier archivo .tf
  - Usar con precisión los tipos primitivos y complejos de Terraform
  - Escribir cadenas con interpolación, directivas y heredocs
  - Explorar expresiones con terraform console y mantener el estilo con fmt y validate
---

**HCL** (*HashiCorp Configuration Language*) es el lenguaje en el que se escribe Terraform. Está diseñado para ser legible por personas y a la vez fácil de procesar por máquinas. No es un lenguaje de programación general: no tiene bucles `while` ni funciones definidas por el usuario. Es un lenguaje de **configuración** con un sistema de expresiones lo bastante potente para describir infraestructura compleja.

## Argumentos y bloques

Todo archivo de Terraform está hecho de dos construcciones: **argumentos** y **bloques**.

Un **argumento** asigna un valor a un nombre:

```hcl
filename = "hola.txt"
```

Un **bloque** es un contenedor con un **tipo**, cero o más **etiquetas** y un **cuerpo** entre llaves:

```hcl
# tipo     etiqueta 1     etiqueta 2
resource   "local_file"   "hola" {
  # cuerpo: argumentos y bloques anidados
  filename = "hola.txt"
  content  = "Hola"
}
```

Cada tipo de bloque define cuántas etiquetas lleva y qué significan. En `resource` la primera es el **tipo de recurso** y la segunda el **nombre local**, que identifica el bloque dentro del módulo. Dentro de un bloque puede haber **bloques anidados**, como `versioning_configuration { ... }` en el ejemplo de S3 del módulo 01.

Los **identificadores** (nombres de argumentos, bloques, variables…) pueden contener letras, dígitos, guiones bajos y guiones, y no pueden empezar por un dígito. Por convención se escriben en `snake_case`.

### Comentarios

```hcl
# Comentario de una línea (el estilo recomendado)
// También de una línea
/*
  Comentario
  de varias líneas
*/
```

### Los bloques de nivel superior

Estos son todos los bloques que pueden aparecer en la raíz de un archivo `.tf`. A lo largo del curso los verás todos:

| Bloque | Para qué sirve | Módulo |
|---|---|---|
| `terraform` | Versión requerida, providers, backend | 02, 04, 10 |
| `provider` | Configura un provider (región, credenciales…) | 04 |
| `resource` | Un objeto de infraestructura que Terraform gestiona | 05 |
| `data` | Lee información existente sin gestionarla | 05 |
| `variable` | Una variable de entrada | 06 |
| `output` | Un valor de salida | 06 |
| `locals` | Valores calculados con nombre | 06 |
| `module` | Llama a otro módulo | 11 |
| `moved` | Declara que un recurso ha cambiado de dirección | 13 |
| `import` | Importa un recurso existente al estado | 13 |
| `removed` | Deja de gestionar un recurso sin destruirlo | 13 |
| `check` | Comprobaciones continuas de la infraestructura | 15 |
| `ephemeral` | Recursos efímeros que nunca se guardan en el estado | 15 |

## Tipos de datos

Terraform tiene un sistema de tipos sencillo pero estricto. Dominarlo evita la mayoría de los errores de los módulos 06 a 08.

### Tipos primitivos

| Tipo | Ejemplos | Notas |
|---|---|---|
| `string` | `"hola"`, `"10.0.0.0/16"` | Unicode. Siempre entre comillas dobles. |
| `number` | `15`, `3.14`, `-2` | Un único tipo para enteros y decimales. |
| `bool` | `true`, `false` | Sin comillas. |

Y un valor especial: **`null`**, que significa "ausencia de valor". Asignar `null` a un argumento equivale a no escribirlo: se usa su valor por defecto. Es muy útil en expresiones condicionales.

### Tipos complejos

Hay dos familias. Las **colecciones** agrupan valores *del mismo tipo*:

| Tipo | Literal | Características |
|---|---|---|
| `list(tipo)` | `["a", "b", "c"]` | Ordenada, admite duplicados, se accede por índice: `lista[0]`. |
| `set(tipo)` | No tiene literal propio; se obtiene con `toset([...])` | Sin orden ni duplicados. No admite índice. |
| `map(tipo)` | `{ dev = "t3.micro", prod = "m5.large" }` | Claves de tipo string. Se accede con `mapa["dev"]` o `mapa.dev`. |

Los **tipos estructurales** agrupan valores *de tipos distintos*:

| Tipo | Ejemplo | Características |
|---|---|---|
| `object({...})` | `{ nombre = "web", puerto = 80, publico = true }` | Atributos con nombre y tipo fijo cada uno. |
| `tuple([...])` | `["web", 80, true]` | Secuencia con un tipo fijo por posición. |

```hcl
locals {
  zonas      = ["eu-west-1a", "eu-west-1b"]           # list(string)
  puertos    = toset([80, 443, 443])                  # set(number) → {80, 443}
  tamanos    = { dev = "pequeño", prod = "grande" }   # map(string)
  servidor   = { nombre = "web", cpu = 2, ssd = true } # object
  mezcla     = ["web", 80, true]                      # tuple
}
```

::: deep Conversión automática de tipos
Terraform convierte tipos automáticamente cuando no hay ambigüedad: el número `80` se convierte en la cadena `"80"` si un argumento espera string, y `"true"` en `true` si espera bool. Un literal `[...]` es en realidad una **tupla**, y un `{...}` un **objeto**; Terraform los convierte en `list` o `map` cuando el contexto lo pide. Por eso `["a", 1]` es válido como tupla pero falla si una variable exige `list(number)`. Las funciones `tostring`, `tonumber`, `tobool`, `tolist`, `toset` y `tomap` fuerzan la conversión explícitamente.
:::

### Acceder a los valores

```hcl
local.zonas[0]              # "eu-west-1a"
local.tamanos["prod"]       # "grande"
local.tamanos.prod          # "grande" (sintaxis de atributo)
local.servidor.cpu          # 2
length(local.zonas)         # 2
```

## Cadenas de texto

### Escapes

Dentro de las comillas dobles se usan secuencias de escape: `\n` (salto de línea), `\t` (tabulador), `\"` (comillas), `\\` (barra invertida). Para escribir literalmente `${` o `%{` se duplica el primer carácter: `$${` y `%%{`.

### Interpolación

La secuencia `${ ... }` inserta el resultado de una expresión dentro de una cadena:

```hcl
nombre = "servidor-${var.entorno}-${count.index + 1}"
```

Si una cadena es *solo* una interpolación (`"${var.nombre}"`), escribe directamente la expresión (`var.nombre`). Desde Terraform 0.12 la interpolación sola es innecesaria, y `terraform fmt` no la corrige por ti, pero TFLint sí te avisará.

### Directivas

Las directivas `%{ ... }` añaden lógica dentro de una cadena:

```hcl
saludo = "Hola, %{ if var.nombre != "" }${var.nombre}%{ else }desconocido%{ endif }."

lista = <<EOT
%{ for s in var.servidores ~}
- ${s}
%{ endfor ~}
EOT
```

El símbolo `~` junto a una llave **elimina los espacios en blanco y el salto de línea** de ese lado, para controlar con precisión el resultado.

::: warning Directivas dentro de heredocs indentados
Combinar directivas `%{ }` con un heredoc `<<-EOT` indentado da resultados sorprendentes: tras la primera directiva, Terraform deja de quitar la indentación de las líneas siguientes. Si necesitas directivas en un texto largo, escribe el heredoc sin indentar (`<<EOT`) o, mejor aún, lleva el texto a un archivo de plantilla con `templatefile()` (módulo 07).
:::

### Heredocs

Para textos de varias líneas se usan *heredocs*:

```hcl
script = <<EOT
#!/bin/bash
echo "Respeta la indentación tal cual"
EOT

politica = <<-EOT
    Con el guion, Terraform elimina la indentación común
    de todas las líneas, así que puedes indentar el bloque
    junto al resto del código.
  EOT
```

`EOT` es solo una convención: vale cualquier identificador, siempre que el cierre coincida. Para generar JSON o YAML **no uses heredocs**: usa `jsonencode()` y `yamlencode()`, que generan siempre sintaxis válida (módulo 07).

## Referencias entre bloques

Los bloques se conectan mediante **referencias**. Estas son todas las formas de referirse a algo en Terraform:

| Referencia | Qué devuelve |
|---|---|
| `<TIPO>.<NOMBRE>.<ATRIBUTO>` | Un atributo de un recurso: `random_pet.mascota.id` |
| `data.<TIPO>.<NOMBRE>.<ATRIBUTO>` | Un atributo de un data source |
| `var.<NOMBRE>` | El valor de una variable de entrada |
| `local.<NOMBRE>` | Un valor local (fíjate: el bloque es `locals`, la referencia `local`) |
| `module.<NOMBRE>.<OUTPUT>` | Un output de un módulo hijo |
| `path.module` | Ruta de la carpeta del módulo actual |
| `path.root` | Ruta del módulo raíz |
| `path.cwd` | Directorio desde el que se ejecuta Terraform |
| `terraform.workspace` | Nombre del workspace actual (módulo 12) |
| `count.index`, `each.key`, `each.value` | Dentro de recursos con `count` o `for_each` (módulo 08) |
| `self` | El propio recurso, dentro de provisioners y condiciones (módulos 08 y 14) |

Cada referencia a otro recurso crea una **dependencia implícita**: Terraform sabe que debe crear primero el recurso referenciado. Es la base del grafo que veremos en el módulo 05.

## Estilo y convenciones

El código Terraform se lee muchas más veces de las que se escribe. Estas convenciones son las que verás en cualquier equipo profesional:

- **Dos espacios** de indentación, nunca tabuladores.
- **Signos `=` alineados** en argumentos consecutivos.
- Argumentos simples primero, bloques anidados después, y los meta-argumentos (`count`, `for_each`, `depends_on`, `lifecycle`) en posiciones fijas (módulo 08).
- Nombres en `snake_case`, sin repetir el tipo: `resource "aws_s3_bucket" "logs"`, no `"bucket_logs"` ni `"logs-bucket"`.
- Si solo hay un recurso de un tipo en el módulo y no hay un nombre mejor, se suele llamar `this` o `main`.

La mayoría de estas reglas las aplica **automáticamente `terraform fmt`**. Configura tu editor para ejecutarlo al guardar y no vuelvas a pensar en ello.

### terraform console

`terraform console` abre una consola interactiva donde puedes evaluar cualquier expresión con acceso a tus variables, locales y al estado. Es la mejor herramienta para aprender funciones y depurar expresiones:

```console
$ terraform console
> 1 + 2 * 3
7
> upper("hola")
"HOLA"
> local.tamanos["prod"]
"grande"
> [for z in local.zonas : upper(z)]
[
  "EU-WEST-1A",
  "EU-WEST-1B",
]
> exit
```

También acepta expresiones por la entrada estándar, útil en scripts: `echo 'local.zonas' | terraform console`.

::: exam
Asegúrate de distinguir `list` (ordenada, con duplicados), `set` (sin orden ni duplicados) y `map` (claves string), y de saber que `object` y `tuple` mezclan tipos. Es frecuente una pregunta sobre qué tipo usar en un escenario dado, y otra sobre cómo se referencia un local (`local.x`, no `locals.x`).
:::

## Laboratorio: explorar HCL

::: lab labs/03-hcl
Un proyecto sin recursos, solo con valores locales y outputs, para practicar tipos, cadenas y la consola. Incluye un archivo mal formateado y una carpeta con errores para practicar `fmt` y `validate`.
:::

```console
$ lab go 03
$ ls
README.md  con-errores  mal-formateado.tf  tipos.tf
$ terraform init
```

Como el proyecto no usa ningún provider, `init` termina enseguida.

**1. Explora los tipos.** Abre `tipos.tf` en tu editor y después ejecuta:

```console
$ terraform apply
$ terraform output
$ terraform output -json | jq
```

Aunque no hay recursos, `apply` registra los outputs en el estado. Compara cómo aparecen una lista, un set y un mapa en la salida JSON.

**2. Juega en la consola.** Ejecuta `terraform console` y evalúa:

```console
$ terraform console
> local.servidores
> local.servidores[0].nombre
> length(local.puertos)
> local.puertos[0]
> keys(local.tamanos)
> local.informe
> exit
```

`local.puertos[0]` falla. Lee el mensaje de error: un **set no tiene índice**. Convierte el set en lista con `tolist(local.puertos)[0]` y vuelve a intentarlo.

**3. Formatea.** El archivo `mal-formateado.tf` es válido, pero ilegible:

```console
$ terraform fmt -check
mal-formateado.tf
$ terraform fmt -diff
$ terraform fmt
```

`-check` no cambia nada y devuelve un código de error si hay algo que formatear (así lo usarás en CI); `-diff` muestra qué cambiaría.

**4. Lee errores.** La carpeta `con-errores` contiene tres fallos típicos. Entra e intenta inicializar:

```console
$ cd con-errores
$ terraform init
Error: Unsupported argument
  on main.tf line 19, in output "resumen":
  19:   descripcion = "Resumen del despliegue"
An argument named "descripcion" is not expected here. Did you mean "description"?
```

Ni siquiera `init` funciona: la configuración tiene que ser sintácticamente válida antes de inicializar. Lee el error con calma: Terraform indica archivo, línea, qué ha encontrado y, a menudo, una sugerencia. Corrígelo, repite `terraform init` y después `terraform validate` para descubrir los dos errores restantes. Termina cuando `validate` diga *Success!*.

::::: challenge
Añade a `tipos.tf` un local `inventario` que sea un mapa de objetos (nombre del servidor → `{ cpu = número, discos = lista de números }`) con al menos dos servidores, y un output que muestre la CPU del segundo. Después, en la consola, obtén la suma de los discos del primero con la función `sum`.

::: solution
```hcl
locals {
  inventario = {
    web = { cpu = 2, discos = [20, 50] }
    db  = { cpu = 8, discos = [100, 500, 500] }
  }
}

output "cpu_db" {
  value = local.inventario["db"].cpu
}
```

```console
$ terraform console
> sum(local.inventario.web.discos)
70
```

Los errores de `con-errores/main.tf` y su corrección están comentados en `labs/03-hcl/solucion/README.md`.
:::
:::::

```quiz
? En el bloque resource "aws_instance" "web" { ... }, ¿qué es "web"?
- El tipo de recurso
+ El nombre local, que identifica el bloque dentro del módulo
- El nombre que tendrá la máquina en AWS
- Una etiqueta opcional que se puede omitir
> La primera etiqueta es el tipo (aws_instance) y la segunda el nombre local. El nombre real en AWS lo decide un argumento, como tags.Name.

? Necesitas una colección de puertos sin duplicados y en la que el orden no importa. ¿Qué tipo usas?
- list(number)
+ set(number)
- map(number)
- tuple([number])
> Un set no tiene orden ni duplicados. Por eso tampoco admite acceso por índice.

? ¿Cómo se referencia el valor "region" definido en un bloque locals?
- locals.region
+ local.region
- var.region
- ${locals.region}
> El bloque se llama locals (en plural), pero cada valor se referencia con local.<nombre>.

? ¿Qué hace el guion en un heredoc <<-EOT?
+ Elimina la indentación común de todas las líneas
- Elimina los saltos de línea
- Desactiva la interpolación
- Hace que el texto se trate como JSON
> Con <<- Terraform quita los espacios iniciales comunes, así que puedes indentar el heredoc junto al código.

? ¿Qué comando usarías en un pipeline de CI para fallar si el código no está bien formateado, sin modificarlo?
- terraform validate
- terraform fmt
+ terraform fmt -check
- terraform plan -check
> fmt -check no reescribe archivos: lista los mal formateados y termina con un código de error distinto de cero.

? ¿Qué devuelve la expresión toset(["a", "b", "a"])?
- ["a", "b", "a"]
+ Un set con dos elementos: "a" y "b"
- Un error, porque hay duplicados
- {"a" = "b"}
> Al convertir a set se eliminan los duplicados.
```
