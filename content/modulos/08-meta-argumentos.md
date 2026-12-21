---
title: Meta-argumentos y ciclo de vida
short: Meta-argumentos
stage: nucleo
duration: 75
lab: 08-meta-argumentos
summary: Crear muchas instancias con count y for_each sin caer en sus trampas, controlar el ciclo de vida de cada recurso y proteger la infraestructura con condiciones personalizadas.
objectives:
  - Crear múltiples instancias con count y for_each, y elegir el adecuado en cada caso
  - Explicar el problema del desplazamiento de índices de count
  - Usar create_before_destroy, prevent_destroy, ignore_changes y replace_triggered_by
  - Validar supuestos con preconditions y postconditions
---

Los **meta-argumentos** son argumentos que no pertenecen a ningún provider: los entiende Terraform y funcionan igual en cualquier recurso. Ya conoces dos (`depends_on` y `provider`). En este módulo verás los que más poder dan y, por tanto, más errores provocan: `count`, `for_each` y `lifecycle`.

| Meta-argumento | Para qué | En recursos | En módulos |
|---|---|---|---|
| `count` | Crear N instancias idénticas | Sí | Sí |
| `for_each` | Crear una instancia por elemento de un mapa o set | Sí | Sí |
| `depends_on` | Dependencias explícitas | Sí | Sí |
| `provider` / `providers` | Elegir configuración de provider | `provider` | `providers` |
| `lifecycle` | Personalizar el ciclo de vida | Sí | No |

## count

`count` crea tantas instancias como indique un número entero:

```hcl
resource "aws_s3_bucket" "logs" {
  count  = 3
  bucket = "logs-${count.index}"   # logs-0, logs-1, logs-2
}
```

- Dentro del bloque, **`count.index`** vale el número de la instancia, empezando en 0.
- El recurso pasa a ser una **lista**: cada instancia tiene la dirección `aws_s3_bucket.logs[0]`, `[1]`, `[2]`.
- Para referenciar una instancia usa su índice; para todas, un splat: `aws_s3_bucket.logs[*].arn`.

### Recursos condicionales

El uso más habitual y más legítimo de `count` es **crear algo o no** según una condición:

```hcl
resource "aws_cloudwatch_dashboard" "principal" {
  count = var.crear_dashboard ? 1 : 0
  # ...
}

output "dashboard" {
  # one() devuelve el único elemento o null si la lista está vacía.
  value = one(aws_cloudwatch_dashboard.principal[*].dashboard_arn)
}
```

## for_each

`for_each` crea una instancia por cada elemento de un **mapa** o de un **set de cadenas**:

```hcl
resource "docker_container" "web" {
  for_each = {
    blog = { puerto = 8085, titulo = "Blog" }
    docs = { puerto = 8086, titulo = "Documentación" }
  }

  name = "web-${each.key}"            # web-blog, web-docs
  ports {
    internal = 80
    external = each.value.puerto
  }
}
```

- **`each.key`** es la clave del mapa (o el elemento del set) y **`each.value`** su valor (en un set, igual que la clave).
- El recurso pasa a ser un **mapa**: las instancias se llaman `docker_container.web["blog"]` y `docker_container.web["docs"]`.
- Para referenciarlas todas usa una expresión `for` o `values()`: el splat `[*]` no funciona con mapas.

Una lista no es válida en `for_each`: conviértela con `toset()`. Y recuerda que las **claves deben conocerse durante el plan**: no pueden depender de atributos *known after apply* de otros recursos. Si lo intentas, Terraform dice `The "for_each" value depends on resource attributes that cannot be determined until apply`. Construye las claves a partir de variables o de valores estáticos.

### Encadenar recursos

`for_each` acepta otro recurso con `for_each`, lo que permite crear un recurso "hijo" por cada "padre":

```hcl
resource "aws_s3_bucket" "datos" {
  for_each = toset(["clientes", "pedidos"])
  bucket   = "empresa-${each.key}"
}

resource "aws_s3_bucket_versioning" "datos" {
  for_each = aws_s3_bucket.datos         # mismas claves que el recurso padre
  bucket   = each.value.id
  versioning_configuration {
    status = "Enabled"
  }
}
```

## count frente a for_each

Los dos crean varias instancias, pero **identifican las instancias de forma distinta**: `count` por posición y `for_each` por clave. Esta diferencia es la causa de uno de los errores más caros de Terraform.

Imagina tres buckets creados con `count` a partir de la lista `["pedidos", "facturas", "envios"]`. El estado guarda `[0] = pedidos`, `[1] = facturas`, `[2] = envios`. Ahora eliminas `"pedidos"` de la lista:

```plan
  # aws_s3_bucket.con_count[0] must be replaced
-/+ resource "aws_s3_bucket" "con_count" {
      ~ bucket = "curso-08-count-pedidos" -> "curso-08-count-facturas" # forces replacement
    }

  # aws_s3_bucket.con_count[1] must be replaced
-/+ resource "aws_s3_bucket" "con_count" {
      ~ bucket = "curso-08-count-facturas" -> "curso-08-count-envios" # forces replacement
    }

  # aws_s3_bucket.con_count[2] will be destroyed
  # (because index [2] is out of range for count)
  - resource "aws_s3_bucket" "con_count" {
      - bucket = "curso-08-count-envios" -> null
    }

  # aws_s3_bucket.con_for_each["pedidos"] will be destroyed
  # (because key ["pedidos"] is not in for_each map)
  - resource "aws_s3_bucket" "con_for_each" {
      - bucket = "curso-08-foreach-pedidos" -> null
    }
```

Con `count`, todos los elementos posteriores **se desplazan una posición**: Terraform cree que el índice 0 ahora debe ser "facturas", así que reemplaza dos buckets y destruye un tercero. Con datos reales, habrías perdido el contenido de los tres. Con `for_each`, la identidad es la clave `"pedidos"`, y solo se destruye lo que has quitado.

| | `count` | `for_each` |
|---|---|---|
| Identidad de cada instancia | Posición: `[0]`, `[1]` | Clave: `["blog"]` |
| Entrada | Un número | Un mapa o un set de cadenas |
| Quitar un elemento intermedio | Desplaza y reemplaza los siguientes | Solo afecta a ese elemento |
| Instancias distintas entre sí | Incómodo (indexar listas paralelas) | Natural (`each.value`) |
| Uso recomendado | Crear 0 o 1 instancia; N instancias realmente idénticas | Casi todo lo demás |

::: tip Regla práctica
Si las instancias tienen **nombre propio** o configuración distinta, usa `for_each`. Reserva `count` para "crear o no crear" y para réplicas idénticas e intercambiables.
:::

## El bloque lifecycle

`lifecycle` cambia la forma en que Terraform crea, actualiza y destruye un recurso. Tiene cinco argumentos y dos tipos de bloque (condiciones):

```hcl
resource "docker_container" "api" {
  # ...
  lifecycle {
    create_before_destroy = true
    prevent_destroy       = false
    ignore_changes        = [labels]
    replace_triggered_by  = [terraform_data.config.output]

    precondition  { condition = ..., error_message = "..." }
    postcondition { condition = ..., error_message = "..." }
  }
}
```

::: warning Valores literales
Los argumentos de `lifecycle` se procesan antes de evaluar expresiones, así que solo admiten **valores literales**: `prevent_destroy = var.proteger` no funciona. Si necesitas que varíe por entorno, tendrás que usar recursos o módulos distintos.
:::

### create_before_destroy

Por defecto, un reemplazo **destruye primero y crea después** (`-/+`), lo que implica un corte de servicio. Con `create_before_destroy = true`, Terraform **crea el sustituto antes** de destruir el original, y el plan lo muestra con `+/-`:

```plan
+/- create replacement and then destroy

  # docker_container.api must be replaced
+/- resource "docker_container" "api" {
      ~ name = "curso-08-api-v1-0" -> "curso-08-api-v1-1" # forces replacement
    }
```

Durante el apply verás que el objeto antiguo pasa a ser un **objeto *deposed*** (depuesto): sigue existiendo y el estado lo recuerda hasta que se destruye con éxito.

La trampa: si el recurso tiene un **nombre único** que no cambia, el nuevo no podrá crearse mientras exista el viejo (dos buckets no pueden llamarse igual). Por eso se combina con nombres que cambian o con argumentos como `name_prefix`, que generan un nombre único. Además, la opción se **propaga** a las dependencias: todo lo que depende de un recurso con `create_before_destroy` se comporta igual.

### prevent_destroy

Con `prevent_destroy = true`, cualquier plan que destruya el recurso **falla con un error**. Es una red de seguridad para bases de datos, buckets con datos o claves de cifrado:

```console
$ terraform destroy
╷
│ Error: Instance cannot be destroyed
│
│   on ciclo-de-vida.tf line 45:
│   45: resource "aws_s3_bucket" "critico" {
│
│ Resource aws_s3_bucket.critico has lifecycle.prevent_destroy set, but the
│ plan calls for this resource to be destroyed.
╵
```

Pero ojo: si **borras el bloque entero** del código (incluido su `lifecycle`), la protección desaparece con él. Complementa `prevent_destroy` con las protecciones del propio proveedor (`deletion_protection` en bases de datos, bloqueo de objetos en S3) y con permisos.

### ignore_changes

`ignore_changes` le dice a Terraform que **no revierta** cambios en ciertos atributos hechos fuera de Terraform. Es útil cuando otro sistema gestiona legítimamente ese valor:

```hcl
resource "aws_autoscaling_group" "web" {
  desired_capacity = 2
  # ...
  lifecycle {
    # El autoescalado cambia la capacidad: no queremos devolverla a 2 en cada apply.
    ignore_changes = [desired_capacity]
  }
}
```

Acepta una lista de atributos (también elementos de mapas: `tags["UltimoDespliegue"]`) o la palabra clave `all`. El valor del código **solo se usa al crear** el recurso. Úsalo con moderación: cada atributo ignorado es una parte de la infraestructura que el código ya no describe fielmente.

### replace_triggered_by

`replace_triggered_by` **reemplaza el recurso cuando cambia otro**, aunque ninguno de sus propios argumentos haya cambiado. Acepta referencias a recursos completos o a atributos concretos:

```hcl
resource "terraform_data" "config_api" {
  input = var.config_api      # cuando cambia este valor, terraform_data se actualiza
}

resource "docker_container" "api" {
  # ...
  lifecycle {
    replace_triggered_by = [terraform_data.config_api]
  }
}
```

```plan
  # docker_container.api will be replaced due to changes in replace_triggered_by
  # terraform_data.config_api will be updated in-place
```

**`terraform_data`** es un recurso integrado en Terraform (no necesita provider) que simplemente guarda un valor. Es la herramienta estándar para disparar reemplazos a partir de variables, porque `replace_triggered_by` solo acepta referencias a recursos.

## Condiciones personalizadas

Terraform permite declarar **supuestos** sobre tu infraestructura y fallar con un mensaje claro cuando no se cumplen:

- Una **`precondition`** se comprueba **antes** de crear o modificar el recurso. Sirve para validar entradas o combinaciones que una sola variable no puede validar.
- Una **`postcondition`** se comprueba **después**, y puede usar `self` para referirse al propio recurso. Sirve para garantizar que el resultado es el esperado antes de que otros recursos dependan de él.

```hcl
resource "docker_container" "web" {
  for_each = var.webs
  # ...
  lifecycle {
    precondition {
      condition     = each.value.puerto != 8080
      error_message = "El puerto 8080 lo usa la web del curso. Elige otro para '${each.key}'."
    }
  }
}

data "aws_ami" "base" {
  # ...
  lifecycle {
    postcondition {
      condition     = self.architecture == "x86_64"
      error_message = "La imagen base debe ser x86_64."
    }
  }
}
```

Las condiciones pueden ir en `resource`, `data` y `output`. Junto con la validación de variables y los bloques `check` (módulo 15), forman un sistema completo de comprobaciones:

| Mecanismo | Cuándo se evalúa | Si falla |
|---|---|---|
| `validation` en `variable` | Al recibir el valor | Error: no se planifica |
| `precondition` | Antes de crear o cambiar el recurso | Error: el recurso no se toca |
| `postcondition` | Después de crear, cambiar o leer | Error: se detiene lo que depende de él |
| `check` (módulo 15) | Al final del plan y del apply | Solo un aviso |

## Orden de los argumentos

Por convención, los meta-argumentos ocupan posiciones fijas en el bloque, para que se vean de un vistazo:

```hcl
resource "docker_container" "web" {
  for_each = var.webs                # 1. count o for_each, primero

  name  = "web-${each.key}"          # 2. argumentos
  image = docker_image.nginx.image_id

  ports {                            # 3. bloques anidados
    internal = 80
    external = each.value.puerto
  }

  lifecycle {                        # 4. lifecycle
    create_before_destroy = true
  }

  depends_on = [docker_network.app]  # 5. depends_on, al final
}
```

::: exam
Imprescindible: la diferencia entre `count` y `for_each` (y el desplazamiento de índices), `count.index`, `each.key`/`each.value`, que `for_each` acepta mapas y sets (no listas), el comportamiento de cada argumento de `lifecycle` y que `prevent_destroy` no protege si se elimina el bloque.
:::

## Laboratorio: muchas instancias, un ciclo de vida

::: lab labs/08-meta-argumentos
Buckets con `count` y con `for_each` para comparar su comportamiento, dos webs con `for_each` sobre un mapa, y un recurso para cada argumento de `lifecycle`.
:::

**1. Despliega todo.**

```console
$ lab go 08
$ terraform init
$ terraform apply
$ terraform state list
```

Observa las direcciones en el estado: `aws_s3_bucket.con_count[0]` frente a `aws_s3_bucket.con_for_each["envios"]`. Abre **http://localhost:8085** y **http://localhost:8086**.

**2. El desplazamiento de índices.** Simula que eliminas la primera cola:

```console
$ terraform plan -var 'colas=["facturas","envios"]'
```

Cuenta cuántos buckets se reemplazan o destruyen con `count` y cuántos con `for_each`. No apliques.

**3. ignore_changes.** Otro sistema cambia el timeout de la cola:

```console
$ Q=$(aws sqs get-queue-url --queue-name curso-08-trabajos --query QueueUrl --output text)
$ aws sqs set-queue-attributes --queue-url "$Q" --attributes VisibilityTimeout=120
$ terraform plan
No changes. Your infrastructure matches the configuration.
```

Comenta el `ignore_changes` en `ciclo-de-vida.tf` y vuelve a planificar: ahora Terraform quiere devolverlo a 30. Restaura la línea.

**4. create_before_destroy.**

```console
$ terraform apply -var version_api=1.1
```

En la salida, el contenedor nuevo se crea **antes** de destruir el *deposed object*. Ejecuta `docker ps --filter name=curso-08-api` durante o después del apply.

**5. replace_triggered_by.**

```console
$ terraform plan -var version_api=1.1 -var config_api=v2
```

**6. precondition.**

```console
$ terraform plan -var 'webs={blog={puerto=8080,titulo="Blog"}}'
```

**7. prevent_destroy.** Descomenta `prevent_destroy = true` en `ciclo-de-vida.tf`, ejecuta `terraform destroy -var version_api=1.1` y lee el error. Vuelve a comentarlo y destruye todo.

:::: challenge
Convierte el recurso `aws_s3_bucket.con_count` para que use `for_each` **sin destruir ni recrear** los buckets existentes. Pista: el plan no basta; necesitas decirle a Terraform que `con_count[0]` ahora se llama `con_count["pedidos"]`.

::: solution
Cambia `count` por `for_each = toset(var.colas)` y el nombre por `"curso-08-count-${each.key}"`. Después declara cómo se movieron las instancias con bloques `moved`:

```hcl
moved {
  from = aws_s3_bucket.con_count[0]
  to   = aws_s3_bucket.con_count["pedidos"]
}
moved {
  from = aws_s3_bucket.con_count[1]
  to   = aws_s3_bucket.con_count["facturas"]
}
moved {
  from = aws_s3_bucket.con_count[2]
  to   = aws_s3_bucket.con_count["envios"]
}
```

El plan mostrará `has moved to` y *0 to add, 0 to destroy*. Recuerda actualizar el output, que usaba un splat. Profundizaremos en `moved` en el módulo 13.
:::
::::

```quiz
? Tienes resource "aws_instance" "web" con count = 3 y eliminas el primer elemento de la lista de la que salen sus nombres. ¿Qué ocurre?
- Solo se destruye la primera instancia
+ Las instancias posteriores se desplazan de índice, por lo que se reemplazan, y la última se destruye
- Terraform muestra un error
- No ocurre nada hasta que se ejecuta terraform refresh
> count identifica por posición: al quitar un elemento intermedio, los índices siguientes cambian de valor. Con for_each solo se destruiría el elemento eliminado.

? ¿Qué valores acepta for_each?
- Una lista o un número
+ Un mapa o un set de cadenas
- Solo un mapa de objetos
- Cualquier colección, incluidas listas
> for_each necesita claves únicas: un mapa o un set de strings. Una lista se convierte con toset().

? Necesitas que un bucket con datos nunca se destruya por accidente con un apply. ¿Qué usas?
- ignore_changes = all
+ lifecycle { prevent_destroy = true }
- create_before_destroy = true
- depends_on
> prevent_destroy hace fallar cualquier plan que destruya el recurso. No protege si se elimina el bloque del código.

? Un recurso con create_before_destroy = true tiene un nombre fijo y único, y un cambio obliga a reemplazarlo. ¿Qué es probable que ocurra?
+ El apply falla, porque el nuevo recurso no puede crearse con el mismo nombre mientras existe el antiguo
- Terraform renombra automáticamente el recurso antiguo
- Se destruye primero el antiguo
- Terraform ignora create_before_destroy
> Para usar create_before_destroy con nombres únicos hay que generar nombres distintos (por ejemplo con name_prefix).

? Quieres que un contenedor se reemplace cada vez que cambia una variable que no usa en ninguno de sus argumentos. ¿Qué combinación es la adecuada?
- ignore_changes y depends_on
+ terraform_data con esa variable como input, y replace_triggered_by apuntando a ese terraform_data
- prevent_destroy y count
- Un provisioner local-exec
> replace_triggered_by solo admite referencias a recursos o sus atributos; terraform_data convierte una variable en un recurso que cambia.

? ¿Qué diferencia hay entre precondition y postcondition?
- precondition solo funciona en variables y postcondition en outputs
+ precondition se evalúa antes de crear o modificar el recurso; postcondition después, y puede usar self
- No hay diferencia, son sinónimos
- postcondition solo genera un aviso
> Ambas detienen la ejecución si fallan. La postcondition valida el resultado real del recurso mediante self.

? ¿Cómo se referencia la instancia "blog" de un recurso docker_container.web creado con for_each?
- docker_container.web[0]
- docker_container.web.blog
+ docker_container.web["blog"]
- docker_container["blog"].web
> Las instancias de for_each se direccionan con la clave entre corchetes y comillas.
```
