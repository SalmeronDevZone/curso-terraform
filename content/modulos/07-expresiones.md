---
title: Expresiones y funciones
short: Expresiones y funciones
stage: nucleo
duration: 75
lab: 07-expresiones
summary: Operadores, condicionales, expresiones for, splat, bloques dynamic, plantillas y las funciones integradas que más se usan en el trabajo diario.
objectives:
  - Transformar y filtrar colecciones con expresiones for y splat
  - Generar bloques anidados repetidos con dynamic
  - Elegir la función integrada adecuada para cadenas, colecciones, redes y codificación
  - Generar archivos de configuración con templatefile, jsonencode y yamlencode
---

Las expresiones son lo que convierte HCL en algo más que un archivo de configuración estático. Con ellas calculas nombres, filtras listas, generas bloques repetidos y produces archivos JSON o HTML a partir de tus variables. Este módulo es denso, así que ten `terraform console` abierta mientras lo lees y prueba cada ejemplo.

## Operadores

| Tipo | Operadores | Ejemplo |
|---|---|---|
| Aritméticos | `+ - * / %` y el signo `-` | `var.replicas * 2` |
| Comparación | `== != < <= > >=` | `var.puerto >= 1024` |
| Lógicos | `&& \|\| !` | `local.es_prod && !var.debug` |

La precedencia es la habitual: primero `!` y el signo negativo, después `* / %`, `+ -`, comparaciones, igualdad, `&&` y por último `||`. Usa paréntesis cuando haya dudas.

::: warning Igualdad estricta de tipos
`==` compara también el tipo: `5 == "5"` es `false`. Y comparar colecciones literales puede sorprender, porque `["a"]` es una tupla y una variable `list(string)` no lo es. Para saber si una lista está vacía usa `length(var.lista) == 0`, no `var.lista == []`.
:::

## Expresiones condicionales

La única estructura condicional de HCL es el operador ternario:

```hcl
condición ? valor_si_true : valor_si_false
```

```hcl
restart       = local.es_prod ? "unless-stopped" : "no"
instance_type = var.entorno == "prod" ? "m5.large" : "t3.micro"
```

Las dos ramas deben tener **tipos compatibles**: `var.x ? 1 : "uno"` funciona porque `1` se convierte a cadena, pero `var.x ? [1] : {a = 1}` falla. Un patrón muy habitual es usar `null` en una rama para **omitir un argumento**, de forma que tome su valor por defecto:

```hcl
resource "aws_instance" "web" {
  # ...
  key_name = var.permitir_ssh ? aws_key_pair.admin.key_name : null
}
```

## Expresiones for

Una expresión `for` **transforma una colección en otra**. Los corchetes o llaves exteriores deciden qué produce:

```hcl
# [ ... ] produce una lista (tupla)
[for s in var.nombres : upper(s)]

# { ... } produce un mapa (objeto): hay que indicar clave => valor
{for s in var.nombres : s => length(s)}
```

Se puede iterar sobre listas, sets y mapas, y recibir uno o dos símbolos:

| Origen | Un símbolo | Dos símbolos |
|---|---|---|
| Lista o tupla | `for v in lista` → el elemento | `for i, v in lista` → índice y elemento |
| Mapa u objeto | `for v in mapa` → el valor | `for k, v in mapa` → clave y valor |
| Set | `for v in set` → el elemento | (el primero también es el elemento) |

### Filtrar con if

Una cláusula `if` al final descarta elementos:

```hcl
servicios_publicos = { for nombre, s in var.servicios : nombre => s if s.publico }
```

### Agrupar con ...

Si una expresión `for` produce un mapa con claves repetidas, Terraform da error. Con `...` tras el valor, en lugar de fallar **agrupa** los valores de la misma clave en una lista:

```hcl
# { "plataforma" = ["api", "metricas"], "finanzas" = ["pagos"], ... }
por_equipo = { for nombre, s in var.servicios : s.equipo => nombre... }
```

### Orden de los resultados

Al iterar sobre un mapa o un objeto, Terraform recorre las claves **en orden lexicográfico**, no en el orden en que las escribiste. Al iterar sobre un set de cadenas, también. Tenlo en cuenta cuando el orden importe.

## Expresiones splat

Las *splat expressions* son un atajo para un caso muy común: obtener el mismo atributo de todos los elementos de una lista.

```hcl
# Equivalentes:
[for s in var.servidores : s.nombre]
var.servidores[*].nombre

# Con recursos que usan count (módulo 08):
aws_instance.web[*].id
aws_instance.web[*].private_ip
```

El operador `[*]` solo funciona con **listas, sets y tuplas**. Para mapas (y recursos con `for_each`) usa una expresión `for` o la función `values()`:

```hcl
[for k, inst in aws_instance.web : inst.id]
values(aws_instance.web)[*].id
```

## Bloques dynamic

Algunos argumentos son **bloques anidados** repetibles, como las reglas `ingress` de un grupo de seguridad, los `ports` de un contenedor o los `labels`. No se pueden generar con una expresión `for`, porque no son valores sino bloques. Para eso existe `dynamic`:

```hcl
resource "docker_container" "portal" {
  name  = "portal"
  image = docker_image.nginx.image_id

  dynamic "labels" {           # nombre del bloque que se repite
    for_each = var.etiquetas   # colección que se recorre
    content {                  # cuerpo de cada bloque generado
      label = labels.key       # el iterador se llama como el bloque
      value = labels.value
    }
  }
}
```

Con `var.etiquetas = { curso = "terraform", entorno = "dev" }`, esto genera exactamente lo mismo que:

```hcl
  labels {
    label = "curso"
    value = "terraform"
  }
  labels {
    label = "entorno"
    value = "dev"
  }
```

Dentro de `content`, el **iterador** tiene dos atributos: `.key` (la clave del mapa o el índice de la lista) y `.value` (el elemento). Por defecto se llama igual que el bloque; con el argumento `iterator = regla` puedes darle otro nombre, lo que es imprescindible cuando anidas un `dynamic` dentro de otro.

::: tip No abuses de dynamic
Los bloques `dynamic` hacen el código más difícil de leer. Úsalos cuando el número de bloques dependa realmente de una entrada (una variable o un módulo reutilizable). Si son siempre los mismos tres bloques, escríbelos tal cual.
:::

## Funciones integradas

Terraform incluye más de cien funciones. **No puedes definir funciones propias** (salvo las que aportan los providers, módulo 04), así que conocer las integradas es fundamental. Estas son las que usarás a diario, agrupadas por categoría:

### Cadenas

| Función | Ejemplo | Resultado |
|---|---|---|
| `format` | `format("web-%03d", 7)` | `"web-007"` |
| `join` / `split` | `join(",", ["a", "b"])` | `"a,b"` |
| `replace` | `replace("a b c", " ", "-")` | `"a-b-c"` |
| `lower` / `upper` / `title` | `upper("dev")` | `"DEV"` |
| `trimspace` / `trimprefix` / `trimsuffix` | `trimsuffix("web.tf", ".tf")` | `"web"` |
| `substr` | `substr("terraform", 0, 5)` | `"terra"` |
| `startswith` / `endswith` | `startswith("prod-db", "prod")` | `true` |
| `regex` / `regexall` | `regex("^(\\w+)-", "web-01")` | `["web"]` |

### Colecciones

| Función | Ejemplo | Resultado |
|---|---|---|
| `length` | `length(["a", "b"])` | `2` |
| `concat` | `concat(["a"], ["b", "c"])` | `["a", "b", "c"]` |
| `merge` | `merge({a = 1}, {a = 2, b = 3})` | `{a = 2, b = 3}` |
| `flatten` | `flatten([["a"], ["b", "c"]])` | `["a", "b", "c"]` |
| `distinct` | `distinct(["a", "a", "b"])` | `["a", "b"]` |
| `keys` / `values` | `keys({a = 1, b = 2})` | `["a", "b"]` |
| `lookup` | `lookup(var.tamanos, "qa", "pequeño")` | el valor o el por defecto |
| `contains` | `contains(["dev", "prod"], "dev")` | `true` |
| `element` | `element(["a", "b"], 3)` | `"b"` (da la vuelta) |
| `zipmap` | `zipmap(["a", "b"], [1, 2])` | `{a = 1, b = 2}` |
| `range` | `range(3)` | `[0, 1, 2]` |
| `one` | `one([])` | `null` (y error si hay más de uno) |
| `sort` | `sort(["b", "a"])` | `["a", "b"]` |
| `setunion` / `setintersection` / `setsubtract` | `setsubtract(["a", "b"], ["a"])` | `["b"]` |

::: warning sort() ordena texto
`sort` convierte los elementos en cadenas y los ordena alfabéticamente: `sort([10, 9])` devuelve `["10", "9"]`. En el laboratorio lo verás en `estado.json`, donde los puertos salen como texto.
:::

### Valores ausentes y errores

| Función | Para qué |
|---|---|
| `coalesce(a, b, ...)` | Devuelve el primer argumento que no es `null` ni cadena vacía. |
| `try(expr1, expr2, ...)` | Devuelve la primera expresión que se evalúa **sin error**. Ideal para atributos opcionales: `try(var.config.puerto, 80)`. |
| `can(expr)` | `true` si la expresión no produce error. Se usa sobre todo en validaciones. |

### Redes

Imprescindibles para diseñar redes sin calcular a mano:

```hcl
cidrsubnet("10.0.0.0/16", 8, 2)   # "10.0.2.0/24": añade 8 bits y toma la subred nº 2
cidrhost("10.0.2.0/24", 5)        # "10.0.2.5": la quinta IP de la subred
cidrnetmask("10.0.0.0/16")        # "255.255.0.0"

# Tres subredes /24 consecutivas:
[for i in range(3) : cidrsubnet(var.red, 8, i)]
```

### Codificación

| Función | Uso |
|---|---|
| `jsonencode` / `jsondecode` | Generar o leer JSON: políticas IAM, configuración de aplicaciones. |
| `yamlencode` / `yamldecode` | Lo mismo con YAML: manifiestos de Kubernetes, cloud-init. |
| `base64encode` / `base64decode` | Datos que una API exige en base64 (`user_data`). |
| `urlencode` | Escapar valores dentro de una URL. |

Genera siempre JSON con `jsonencode` en lugar de escribirlo en un heredoc: no te equivocarás con comas y comillas, y Terraform comparará el contenido semánticamente.

```hcl
policy = jsonencode({
  Version = "2012-10-17"
  Statement = [{
    Effect   = "Allow"
    Action   = ["s3:GetObject"]
    Resource = "${aws_s3_bucket.web.arn}/*"
  }]
})
```

### Archivos

| Función | Uso |
|---|---|
| `file(ruta)` | Lee un archivo como texto. |
| `fileexists(ruta)` | Comprueba si existe. |
| `fileset(dir, patrón)` | Lista archivos que cumplen un patrón: `fileset(path.module, "web/**")`. |
| `templatefile(ruta, vars)` | Renderiza una plantilla con variables (siguiente sección). |
| `filebase64` / `filesha256` | Contenido en base64 o su hash, para detectar cambios. |

Las rutas relativas se resuelven desde el directorio de trabajo, así que usa siempre `path.module` como base: `file("${path.module}/scripts/init.sh")`.

### Funciones no deterministas

`timestamp()`, `uuid()` y similares devuelven un valor distinto en cada ejecución. Si las usas en el argumento de un recurso, **cada plan mostrará un cambio**. Para generar un valor aleatorio estable usa el provider `random`; para una marca de tiempo estable, el provider `time` o el recurso `terraform_data`.

## Plantillas con templatefile

Cuando un texto es largo o tiene lógica (HTML, configuraciones de nginx, scripts de arranque), sácalo del `.tf` a un archivo de plantilla. Por convención usa la extensión `.tftpl`:

```text title="plantillas/index.html.tftpl"
<h1>${titulo}</h1>
<ul>
%{ for nombre, s in servicios ~}
  <li>${nombre}: ${s.descripcion} (puerto ${s.puerto})</li>
%{ endfor ~}
</ul>
```

```hcl
locals {
  pagina = templatefile("${path.module}/plantillas/index.html.tftpl", {
    titulo    = var.titulo
    servicios = local.servicios_publicos
  })
}
```

Dentro de la plantilla **solo existen las variables que le pasas** en el mapa: no puede leer `var.`, `local.` ni recursos directamente. Esto es bueno: la plantilla declara explícitamente sus datos de entrada. La sintaxis es la misma de las cadenas (`${}`, `%{ if }`, `%{ for }`, `~`).

## Explorar con terraform console

La consola es tu banco de pruebas. Algunos trucos:

```console
$ terraform console
> type(var.servicios)
map(object({...}))
> var.servicios["api"]
> { for k, s in var.servicios : k => s.puerto if s.puerto > 8000 }
> try(var.servicios["web"].puerto, "no existe")
"no existe"
```

La función `type()` (solo disponible en la consola) muestra el tipo exacto de cualquier valor: muy útil cuando un error dice que los tipos no encajan.

::: exam
Practica la lectura de expresiones `for` (qué producen con `[]` y con `{}`), los splat `[*]`, los bloques `dynamic` (y su iterador `.key`/`.value`) y funciones frecuentes: `lookup`, `merge`, `join`, `split`, `toset`, `cidrsubnet`, `file`, `templatefile`, `jsonencode`. Las preguntas suelen mostrar una expresión y pedir su resultado.
:::

## Laboratorio: un portal generado

::: lab labs/07-expresiones
Un catálogo de servicios en una variable se convierte en una web real: una expresión `for` filtra los servicios públicos, `templatefile` genera el HTML, `jsonencode` un JSON de estado, y un bloque `dynamic` sube todos los archivos al contenedor.
:::

```tree
labs/07-expresiones/
├── variables.tf                # el catálogo de servicios
├── locals.tf                   # for, condicionales, templatefile, jsonencode
├── plantillas/index.html.tftpl
├── main.tf                     # bloques dynamic
└── funciones.tf                # valores para practicar en la consola
```

**1. Despliega el portal.**

```console
$ lab go 07
$ terraform init
$ terraform apply
```

Abre **http://localhost:8084**: solo aparecen los servicios con `publico = true`. Abre también `/estado.json`.

**2. Entiende cada expresión.** Abre la consola y evalúa una a una las expresiones de `locals.tf`:

```console
$ terraform console
> local.servicios_publicos
> local.puertos
> local.por_equipo
> local.resumen
> keys(local.archivos)
```

**3. Practica funciones.**

```console
> local.subredes
> cidrhost(local.subredes[1], 10)
> local.slug
> local.todos_los_equipos
> local.etiquetas_finales
> yamldecode(local.config_yaml)
> sort([10, 9, 100])
> format("%s tiene %d servicios", var.titulo, length(var.servicios))
```

**4. Cambia el catálogo.** Haz público el servicio `metricas` en `variables.tf` y ejecuta `terraform plan`. Observa que el contenedor se **reemplaza**: el provider de Docker no puede cambiar archivos subidos con `upload` en un contenedor que ya existe. Aplica y recarga la web.

**5. Destruye.**

```console
$ terraform destroy
```

:::: challenge
1. En la consola, escribe una expresión que devuelva la **lista de nombres** de los servicios cuyo puerto es mayor que 1000, ordenada alfabéticamente.
2. Añade un local `puertos_por_servicio` que sea un mapa `nombre => puerto` de **todos** los servicios y muéstralo como output.
3. Haz que la página muestre "Sin servicios públicos" si ninguno es público. ¿Ya lo hace? Compruébalo poniendo todos a `false`.

::: solution
```hcl
# 1
sort([for nombre, s in var.servicios : nombre if s.puerto > 1000])

# 2
locals {
  puertos_por_servicio = { for nombre, s in var.servicios : nombre => s.puerto }
}

output "puertos_por_servicio" {
  value = local.puertos_por_servicio
}
```

3: sí, lo hace `local.resumen` con un condicional sobre `length(local.servicios_publicos)`, y el bucle de la plantilla simplemente no produce ningún elemento.
:::
::::

```quiz
? ¿Qué produce [for s in ["a", "b"] : upper(s)]?
+ Una lista: ["A", "B"]
- Un mapa: { a = "A", b = "B" }
- Un set: toset(["A", "B"])
- Un error: falta la clave
> Los corchetes exteriores producen una lista (tupla). Para obtener un mapa se usan llaves y la sintaxis clave => valor.

? Tienes aws_instance.web con count = 3. ¿Qué devuelve aws_instance.web[*].id?
- El id de la primera instancia
+ Una lista con los ids de las tres instancias
- Un mapa índice => id
- Un error: splat no funciona con count
> La expresión splat aplica el acceso al atributo a todos los elementos de la lista. Con for_each, en cambio, el recurso es un mapa y hay que usar for o values().

? ¿Para qué sirve un bloque dynamic?
- Para crear varios recursos a partir de una lista
+ Para generar varios bloques anidados (como ingress o labels) dentro de un recurso a partir de una colección
- Para cargar variables desde un archivo
- Para ejecutar código en tiempo de apply
> dynamic genera bloques anidados repetidos. Para repetir recursos completos se usan count y for_each.

? ¿Qué devuelve lookup({ dev = "small" }, "prod", "medium")?
- "small"
+ "medium"
- null
- Un error: la clave no existe
> lookup devuelve el valor de la clave o, si no existe, el valor por defecto del tercer argumento.

? Usas timestamp() en la etiqueta de un recurso. ¿Qué ocurrirá?
- La etiqueta guardará la fecha de creación y no cambiará
+ Cada plan mostrará un cambio en ese recurso, porque el valor es distinto en cada ejecución
- Terraform no permite funciones en etiquetas
- La etiqueta tendrá el valor known after apply y luego no cambiará
> timestamp() no es determinista. Para valores estables usa los providers time o random.

? Dentro de un archivo de plantilla usado con templatefile, ¿qué valores puedes usar?
- Todas las variables (var.) y locales (local.) del módulo
+ Solo las variables que pasas en el mapa del segundo argumento de templatefile
- Solo los atributos de los recursos
- Ninguno: las plantillas son texto estático
> templatefile aísla la plantilla: solo ve las variables que recibe explícitamente.

? ¿Qué devuelve cidrsubnet("10.0.0.0/16", 8, 1)?
- "10.0.0.1/16"
- "10.1.0.0/16"
+ "10.0.1.0/24"
- "10.0.0.8/24"
> Añade 8 bits al prefijo (/16 → /24) y devuelve la subred número 1 de las 256 posibles.
```
