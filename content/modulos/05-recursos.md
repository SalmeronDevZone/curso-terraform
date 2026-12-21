---
title: Recursos, data sources y dependencias
short: Recursos y dependencias
stage: nucleo
duration: 70
lab: 05-recursos
summary: El ciclo de vida de un recurso, la diferencia entre argumentos y atributos, cómo leer información existente con data sources y cómo construye Terraform su grafo de dependencias.
objectives:
  - Explicar cuándo Terraform actualiza un recurso en el sitio y cuándo lo reemplaza
  - Distinguir argumentos de atributos y usar direcciones de recurso correctamente
  - Leer información existente con data sources y saber cuándo se evalúan
  - Razonar sobre dependencias implícitas y explícitas, y visualizar el grafo
---

Los **recursos** son la razón de ser de Terraform: cada bloque `resource` describe un objeto de infraestructura que Terraform crea y gestiona durante toda su vida. Los **data sources** son su complemento: leen información de objetos que existen fuera de tu configuración. Y entre todos ellos, Terraform construye un **grafo de dependencias** que decide el orden de cada operación.

## Anatomía de un recurso

```hcl
resource "aws_subnet" "publica" {
  vpc_id            = aws_vpc.principal.id
  cidr_block        = "10.20.1.0/24"
  availability_zone = "us-east-1a"

  tags = {
    Name = "publica"
  }
}
```

- **Tipo** (`aws_subnet`): lo define el provider. El prefijo antes del primer guion bajo identifica el provider (`aws`).
- **Nombre local** (`publica`): único entre los recursos del mismo tipo en el módulo. No afecta al objeto real.
- **Argumentos**: lo que tú configuras. Cada tipo de recurso documenta cuáles son obligatorios (*required*) y cuáles opcionales.

### Argumentos y atributos

Un recurso expone dos clases de valores:

- **Argumentos**: los que escribes en el bloque (`cidr_block`, `vpc_id`).
- **Atributos**: los que el recurso **exporta** una vez creado. Incluyen todos los argumentos más los valores **calculados** (*computed*) por el proveedor: el `id`, el `arn`, una IP asignada, una fecha de creación…

Te refieres a cualquiera de ellos con `<TIPO>.<NOMBRE>.<ATRIBUTO>`: `aws_subnet.publica.id`, `aws_subnet.publica.arn`. La documentación de cada recurso en el Registry tiene una sección *Attribute Reference* con todo lo que exporta.

### Direcciones de recurso

Cada instancia de recurso tiene una **dirección** única que usan el plan, el estado y comandos como `terraform state show`:

| Dirección | Qué identifica |
|---|---|
| `aws_vpc.principal` | Un recurso en el módulo raíz |
| `aws_subnet.publica[0]` | Una instancia de un recurso con `count` (módulo 08) |
| `aws_subnet.publica["eu"]` | Una instancia de un recurso con `for_each` |
| `module.red.aws_vpc.principal` | Un recurso dentro del módulo hijo `red` (módulo 11) |
| `data.aws_region.actual` | Un data source |

## El ciclo de vida de un recurso

Para cada recurso, Terraform decide en el plan una de estas acciones, comparando la configuración con el estado refrescado:

```mermaid
flowchart TD
  A{"¿Está en el código?"} -- no --> D["- destroy<br/>borrar el objeto"]
  A -- sí --> B{"¿Existe en el estado?"}
  B -- no --> C["+ create<br/>crear el objeto"]
  B -- sí --> E{"¿Hay diferencias?"}
  E -- no --> N["sin cambios"]
  E -- sí --> F{"¿Algún argumento cambiado<br/>obliga a reemplazar?"}
  F -- no --> U["~ update in-place<br/>modificar el objeto"]
  F -- sí --> R["-/+ replace<br/>destruir y crear"]
```

Lo que decide entre **actualizar** y **reemplazar** es el provider. Algunos argumentos se pueden cambiar sobre la marcha (las etiquetas, el tamaño de algunos discos); otros son inmutables en la API del proveedor (el CIDR de una subred, la zona de disponibilidad, el nombre de un bucket). El plan te lo dice explícitamente:

```plan
  # aws_subnet.publica must be replaced
-/+ resource "aws_subnet" "publica" {
      ~ arn               = "arn:aws:ec2:us-east-1:123456789012:subnet/subnet-5179" -> (known after apply)
      ~ cidr_block        = "10.20.1.0/24" -> "10.20.9.0/24" # forces replacement
      ~ id                = "subnet-5179c9ef4e1603711" -> (known after apply)
        tags              = {
            "Name" = "publica"
        }
        # (4 unchanged attributes hidden)
    }

Plan: 1 to add, 0 to change, 1 to destroy.
```

El comentario **`# forces replacement`** señala el argumento culpable. Fíjate también en el resumen: un reemplazo cuenta como *1 to add* y *1 to destroy*.

::: danger Los reemplazos destruyen datos
Reemplazar una base de datos o un disco significa **perder su contenido**. Antes de aplicar, busca siempre `must be replaced` en el plan. En el módulo 08 verás cómo protegerte con `prevent_destroy` y cómo reducir el corte con `create_before_destroy`.
:::

### Qué hace Terraform en cada operación

| Operación | Qué ocurre |
|---|---|
| **Create** | El provider llama a la API, espera a que el objeto esté listo y guarda sus atributos en el estado. |
| **Read** | En cada plan, el provider consulta el objeto real para detectar cambios hechos fuera de Terraform (*refresh*). |
| **Update** | Solo se envían los argumentos que cambian. El objeto conserva su identidad. |
| **Delete** | Se borra el objeto real y se elimina del estado. |

Algunos recursos tardan en crearse (una base de datos, un clúster). Para ellos existe el bloque anidado `timeouts`, que permite ampliar el tiempo de espera de cada operación si el provider lo admite:

```hcl
resource "aws_db_instance" "principal" {
  # ...
  timeouts {
    create = "60m"
    delete = "2h"
  }
}
```

### Eliminar un recurso

Para eliminar un recurso **se borra su bloque del código** y se aplica. Terraform verá en el estado un objeto que ya no está en la configuración y planificará su destrucción. Si lo que quieres es que Terraform *deje de gestionarlo* sin destruirlo, usa un bloque `removed` (módulo 13).

## Data sources

Un **data source** lee información de algo que existe fuera de tu configuración: un recurso creado a mano, otro creado por otro equipo, o información que solo la API conoce (las zonas disponibles, tu número de cuenta, la última imagen de un sistema operativo).

```hcl
# Zonas de disponibilidad de la región actual
data "aws_availability_zones" "disponibles" {
  state = "available"
}

# La VPC por defecto de la cuenta
data "aws_vpc" "por_defecto" {
  default = true
}

resource "aws_subnet" "publica" {
  vpc_id            = aws_vpc.principal.id
  availability_zone = data.aws_availability_zones.disponibles.names[0]
  # ...
}
```

Los data sources se declaran con el bloque `data`, se referencian con el prefijo `data.` y sus argumentos funcionan como **filtros de búsqueda**. Si la búsqueda no encuentra nada (o encuentra varios resultados cuando se espera uno), el plan falla con un error.

| | `resource` | `data` |
|---|---|---|
| Qué hace | Crea, actualiza y destruye un objeto | Solo lee |
| Ciclo de vida | Gestionado por Terraform | El objeto lo gestiona otro |
| En el estado | Se guarda, con todos sus atributos | Se guarda el último resultado leído, pero no se gestiona |
| Al hacer destroy | El objeto se elimina | No pasa nada |
| Referencia | `aws_vpc.principal.id` | `data.aws_vpc.por_defecto.id` |

### Cuándo se lee un data source

Normalmente los data sources se leen **durante el plan**, así que sus valores ya son conocidos al revisarlo. Pero si un argumento del data source depende de un valor que solo se conocerá tras el apply (un atributo *known after apply*), Terraform **aplaza la lectura** hasta el apply y lo indica con el símbolo `<=`:

```plan
  # data.aws_subnet.elegida will be read during apply
  # (config refers to values not yet known)
 <= data "aws_subnet" "elegida" {
      + id = (known after apply)
    }
```

Lo mismo ocurre si un data source tiene `depends_on`. Un data source aplazado vuelve desconocidos todos los valores que dependen de él, así que el plan pierde precisión. Evita los `depends_on` en data sources salvo que sean imprescindibles.

## Dependencias

Terraform necesita saber en qué orden crear las cosas: la subred necesita la VPC, la ruta necesita la pasarela. Hay dos formas de expresar estas relaciones.

### Dependencias implícitas

Cada vez que un recurso **referencia** un atributo de otro, Terraform crea una dependencia automáticamente:

```hcl
resource "aws_internet_gateway" "principal" {
  vpc_id = aws_vpc.principal.id   # ← esta referencia crea la dependencia
}
```

Es la forma preferida: la dependencia está documentada por el propio dato que fluye entre recursos, y desaparece sola si dejas de usarlo.

### Dependencias explícitas

A veces un recurso depende de otro **sin usar ninguno de sus valores**. El ejemplo clásico es una aplicación que necesita que una política de permisos ya exista para arrancar, aunque no la referencia en ningún argumento. Para estos casos existe el meta-argumento **`depends_on`**:

```hcl
resource "aws_instance" "app" {
  # ...
  # La instancia lee de S3 al arrancar: la política de acceso debe existir antes.
  depends_on = [aws_iam_role_policy.lectura_s3]
}
```

`depends_on` acepta una lista de **referencias a recursos o módulos completos** (no a atributos). Úsalo como último recurso y **comenta siempre por qué** está ahí: es una dependencia que no se deduce del código y que nadie entenderá dentro de seis meses.

::: warning El coste de depends_on
Con `depends_on`, Terraform es más conservador: cualquier cambio pendiente en la dependencia puede volver *known after apply* los valores del recurso dependiente y aplazar sus data sources. Si existe un atributo que expresa la relación, referéncialo en lugar de usar `depends_on`.
:::

## El grafo de dependencias

Con todas las dependencias, Terraform construye un **grafo dirigido acíclico** (*DAG*). Este grafo decide:

- **El orden de creación**: un recurso se crea cuando todas sus dependencias están listas.
- **El paralelismo**: los recursos independientes se procesan a la vez, hasta 10 simultáneos por defecto (`-parallelism=N`).
- **El orden de destrucción**: exactamente el inverso. Primero lo que depende, después aquello de lo que depende.

Este es el grafo de la red del laboratorio, simplificado:

```mermaid
flowchart BT
  IGW[aws_internet_gateway.principal] --> VPC[aws_vpc.principal]
  SUBP[aws_subnet.publica] --> VPC
  SUBV[aws_subnet.privada] --> VPC
  SG[aws_security_group.web] --> VPC
  RT[aws_route_table.publica] --> IGW
  RTA[aws_route_table_association.publica] --> RT
  RTA --> SUBP
  R80[ingress_rule.http] --> SG
  R443[ingress_rule.https] --> SG
  SUBP --> AZ[(data.aws_availability_zones)]
  SUBV --> AZ
```

La VPC no depende de nada (se crea primero); la pasarela, las subredes y el grupo de seguridad se crean en paralelo en cuanto existe la VPC; y la asociación de rutas espera a la tabla de rutas y a la subred.

Si dos recursos dependieran el uno del otro (directa o indirectamente), el grafo tendría un ciclo y Terraform no podría ordenarlos. Lo detecta y muestra un error `Cycle:` con los recursos implicados. La solución suele ser separar una parte de un recurso en otro recurso: por ejemplo, las reglas de un grupo de seguridad en recursos `aws_vpc_security_group_ingress_rule` independientes.

Puedes generar el grafo real con `terraform graph`, que produce formato DOT para Graphviz:

```console
$ terraform graph | dot -Tsvg > grafo.svg
```

::: exam
Muy preguntado: la diferencia entre dependencias implícitas (referencias) y explícitas (`depends_on`), cuándo es necesario `depends_on`, que el orden de destrucción es el inverso del de creación, que `-parallelism` controla cuántas operaciones simultáneas hay (10 por defecto) y que los data sources solo **leen**.
:::

## Laboratorio: una red con dependencias

::: lab labs/05-recursos
Una VPC completa en el AWS simulado: pasarela, dos subredes en zonas distintas, tabla de rutas y grupo de seguridad. Usarás data sources para leer información de la cuenta y visualizarás el grafo de dependencias.
:::

**1. Lee el código.** Abre `data.tf` y `red.tf`. Antes de ejecutar nada, apunta en qué orden crees que se crearán los recursos.

**2. Planifica y aplica.**

```console
$ lab go 05
$ terraform init
$ terraform plan
```

En el plan, los data sources **no aparecen como acciones**: ya se han leído. Sus valores se ven en los recursos que los usan, por ejemplo en `availability_zone`. Aplica y observa el orden y el paralelismo de las creaciones:

```console
$ terraform apply
aws_s3_bucket.logs: Creating...
aws_vpc.principal: Creating...
aws_vpc.principal: Creation complete after 1s [id=vpc-21a0b79b634c9338d]
aws_internet_gateway.principal: Creating...
aws_subnet.privada: Creating...
aws_security_group.web: Creating...
aws_subnet.publica: Creating...
...
```

**3. Visualiza el grafo.**

```console
$ terraform graph | dot -Tsvg > grafo.svg
```

El archivo aparece en `labs/05-recursos/grafo.svg` de tu equipo: ábrelo con el navegador y compáralo con tu predicción.

**4. Provoca un reemplazo.** Cambia el `cidr_block` de la subred privada a `"10.20.5.0/24"` y ejecuta `terraform plan`. Localiza el comentario `# forces replacement`. Después cambia solo su etiqueta `Name` y compara: ahora es una actualización en el sitio (`~`). Aplica los cambios que quieras conservar.

**5. Explora un data source.**

```console
$ terraform state show data.aws_vpc.por_defecto
$ terraform console
> data.aws_availability_zones.disponibles.names
> data.aws_caller_identity.actual.arn
> exit
```

**6. Destruye y fíjate en el orden inverso.**

```console
$ terraform destroy
```

:::: challenge
1. Haz que la VPC se cree **después** de que el bucket de logs tenga el versionado activado, aunque no haya ninguna referencia entre ellos. Comprueba el nuevo orden en el grafo.
2. Añade una tercera subred `extra` (`10.20.3.0/24`) en la **tercera** zona de disponibilidad, usando el data source.

::: solution
```hcl
resource "aws_vpc" "principal" {
  cidr_block           = "10.20.0.0/16"
  enable_dns_hostnames = true

  # La VPC no referencia al bucket, pero debe crearse después de los logs.
  depends_on = [aws_s3_bucket_versioning.logs]
  # ...
}

resource "aws_subnet" "extra" {
  vpc_id            = aws_vpc.principal.id
  cidr_block        = "10.20.3.0/24"
  availability_zone = data.aws_availability_zones.disponibles.names[2]
}
```

Al destruir, el orden se invierte: ahora la VPC (y todo lo que depende de ella) desaparece antes que el bucket. Solución completa en `labs/05-recursos/solucion/`.
:::
::::

```quiz
? Cambias el argumento cidr_block de una subred y el plan muestra "# forces replacement". ¿Qué ocurrirá al aplicar?
- Se modificará el rango de la subred sin interrupción
+ La subred se destruirá y se creará una nueva con el nuevo rango
- Terraform mostrará un error porque no se puede cambiar
- Se creará una segunda subred y se conservará la original
> Es un argumento inmutable en la API: el provider obliga a reemplazar el recurso, lo que cuenta como 1 to add y 1 to destroy.

? ¿Cuál es la diferencia entre un argumento y un atributo de un recurso?
- Son sinónimos
+ Los argumentos los configuras tú; los atributos son lo que el recurso exporta, incluidos los valores calculados como el id
- Los atributos son obligatorios y los argumentos opcionales
- Los argumentos se guardan en el estado y los atributos no
> Los atributos incluyen los argumentos más los valores calculados por el proveedor tras crear el recurso.

? Un recurso A usa aws_s3_bucket.logs.arn en uno de sus argumentos. ¿Qué tipo de dependencia es?
+ Implícita, creada por la referencia
- Explícita, porque usa un atributo
- No hay dependencia: hace falta depends_on
- Una dependencia circular
> Cualquier referencia a otro recurso crea una dependencia implícita. depends_on solo hace falta cuando no hay referencia.

? ¿Cuándo es necesario usar depends_on?
- Siempre que un recurso use un atributo de otro
- Para que los recursos se creen en paralelo
+ Cuando existe una dependencia real que no se refleja en ninguna referencia entre los recursos
- Para que los data sources se lean durante el plan
> depends_on es para dependencias ocultas. Si ya hay una referencia, es redundante y solo hace el plan más conservador.

? ¿En qué orden destruye Terraform los recursos?
- En el mismo orden en que los creó
- En orden alfabético
+ En el orden inverso al de creación, según el grafo de dependencias
- Todos a la vez
> Primero se destruye lo que depende de otros recursos y después aquello de lo que dependen.

? ¿Qué indica el símbolo "<=" en un plan?
- Que el recurso se reemplazará
+ Que un data source se leerá durante el apply porque depende de valores aún desconocidos
- Que el recurso se importará
- Que el output ha cambiado
> Normalmente los data sources se leen en el plan. Si dependen de valores known after apply (o tienen depends_on), su lectura se aplaza al apply.
```
