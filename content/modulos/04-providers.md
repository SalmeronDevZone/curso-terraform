---
title: Providers
short: Providers
stage: nucleo
duration: 55
lab: 04-providers
summary: Qué son los providers, cómo se declaran y versionan, qué protege el lock file y cómo usar varias configuraciones del mismo provider.
objectives:
  - Declarar providers con su dirección de origen y restricciones de versión adecuadas
  - Interpretar el operador ~> y elegir restricciones distintas para módulos raíz y reutilizables
  - Explicar qué guarda .terraform.lock.hcl y cómo actualizarlo de forma controlada
  - Configurar varias instancias de un provider con alias y pasar credenciales de forma segura
---

Terraform Core no sabe crear nada por sí mismo. Todo lo que gestiona (un bucket, un contenedor, un registro DNS, un repositorio de GitHub) lo crea a través de un **provider**. Entender cómo se declaran, versionan y configuran es imprescindible para que tu código funcione igual hoy, dentro de un año y en el portátil de cualquier compañero.

## Qué es un provider

Un provider es un **plugin**: un ejecutable independiente que Terraform descarga y con el que se comunica por gRPC. Cada provider:

- Define un **esquema**: qué tipos de recursos y data sources existen y qué argumentos y atributos tiene cada uno.
- Implementa las operaciones **CRUD** (crear, leer, actualizar, borrar) traduciéndolas a llamadas a una API.
- Decide qué cambios se pueden aplicar en el sitio y cuáles obligan a reemplazar el recurso.
- Se **versiona y publica de forma independiente** de Terraform.

Hay providers para casi cualquier cosa con una API: nubes (AWS, Azure, Google Cloud, Oracle), plataformas (Kubernetes, Helm, Docker), SaaS (GitHub, Cloudflare, Datadog, PagerDuty) y utilidades sin API remota (`random`, `local`, `tls`, `time`, `http`, `archive`).

### El Terraform Registry

El [Terraform Registry](https://registry.terraform.io/browse/providers) publica los providers y su documentación. Cada provider pertenece a uno de estos niveles:

| Nivel | Quién lo mantiene | Ejemplos |
|---|---|---|
| **Official** | HashiCorp | `hashicorp/aws`, `hashicorp/azurerm`, `hashicorp/random` |
| **Partner** | Empresas verificadas, sobre sus propias plataformas | `cloudflare/cloudflare`, `datadog/datadog` |
| **Community** | Particulares o grupos | `kreuzwerker/docker` |

La página de cada recurso en el Registry es tu documentación de referencia: lista sus **argumentos** (lo que tú escribes), sus **atributos** (lo que el provider devuelve) y cómo **importarlo**. La consultarás constantemente.

## Declarar providers

Los providers se declaran en el bloque `required_providers`:

```hcl title="versions.tf"
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 4.7"
    }
  }
}
```

Cada entrada tiene tres partes:

- **Nombre local** (`aws`, `docker`): cómo te refieres al provider dentro de este módulo. Por convención coincide con el tipo del provider, y es el prefijo de sus recursos: `aws_s3_bucket`, `docker_container`.
- **Dirección de origen** (`source`): dónde encontrarlo, con el formato `[HOSTNAME/]NAMESPACE/TYPE`. Si omites el host, se asume `registry.terraform.io`. Un registro privado usaría `app.terraform.io/mi-org/interno`.
- **Restricción de versión** (`version`): qué versiones son aceptables.

::: warning Siempre declara el source
Si un recurso usa un provider que no está en `required_providers`, Terraform asume que está en el namespace `hashicorp`. Con `docker_container` sin declarar, buscaría `hashicorp/docker`, que no existe. Declara siempre todos tus providers con su `source`, también los oficiales.
:::

## Restricciones de versión

Los providers siguen el **versionado semántico** `MAYOR.MENOR.PARCHE`: un cambio de versión mayor puede romper compatibilidad, una menor añade funciones y un parche corrige errores. Las restricciones usan estos operadores:

| Operador | Ejemplo | Significado |
|---|---|---|
| `=` (o nada) | `= 6.2.0` | Exactamente esa versión |
| `!=` | `!= 6.1.0` | Cualquiera excepto esa |
| `>` `>=` `<` `<=` | `>= 5.0, < 7.0` | Comparaciones; se combinan con comas |
| `~>` | `~> 6.2` | **Pesimista**: solo puede crecer el último número indicado |

El operador **`~>`** (*pessimistic constraint*) es el más usado y el más preguntado:

| Restricción | Equivale a | Admite |
|---|---|---|
| `~> 6.2` | `>= 6.2, < 7.0` | 6.2, 6.3, 6.75… pero no 7.0 |
| `~> 6.2.0` | `>= 6.2.0, < 6.3.0` | 6.2.0, 6.2.5… pero no 6.3.0 |
| `~> 6` | `>= 6, < 7`¹ | cualquier 6.x |

¹ Con un solo número, `~> 6` se comporta como `>= 6.0`, pero el uso habitual y recomendado es indicar al menos mayor y menor.

### Qué restricción usar

- En el **módulo raíz** (el proyecto que aplicas), usa `~> MAYOR.MENOR`: aceptas mejoras y correcciones, pero no cambios incompatibles. El lock file se encargará de fijar la versión exacta.
- En un **módulo reutilizable** (módulo 11), usa solo un **mínimo** (`>= 6.0`). Si cada módulo fijara un rango estrecho, combinarlos sería imposible: Terraform necesita encontrar una versión que satisfaga a todos a la vez.

La versión de Terraform se restringe igual con `required_version`.

## El archivo de bloqueo de dependencias

La restricción `~> 6.0` admite decenas de versiones. ¿Cuál se usa? La primera vez, `init` elige **la más reciente que cumpla** y la anota en `.terraform.lock.hcl`:

```hcl title=".terraform.lock.hcl"
# This file is maintained automatically by "terraform init".
# Manual edits may be lost in future updates.

provider "registry.terraform.io/hashicorp/aws" {
  version     = "6.75.0"
  constraints = "~> 6.0"
  hashes = [
    "h1:Xq0y...=",
    "zh:0a1b...",
    # ...
  ]
}
```

A partir de ese momento, **todos los `init` usan exactamente esa versión**, aunque salgan otras nuevas. Así se garantiza que tu equipo y tu pipeline ejecutan el mismo provider. Los `hashes` verifican que el binario descargado no ha sido alterado.

Para actualizar de forma controlada:

```console
$ terraform init -upgrade
- Finding hashicorp/aws versions matching "~> 6.0"...
- Installing hashicorp/aws v6.75.0...
```

Revisa el *changelog* del provider, ejecuta un `plan` para comprobar que no aparecen cambios inesperados y sube el lock file actualizado en un commit propio.

::: deep Hashes de varias plataformas
`init` solo registra los hashes de tu plataforma (por ejemplo `linux_amd64`). Si tu equipo usa macOS con Apple Silicon y el pipeline Linux, alguien acabará viendo un error de checksum. La solución es registrar todas las plataformas del equipo:

```console
$ terraform providers lock -platform=linux_amd64 -platform=darwin_arm64 -platform=windows_amd64
```
:::

## Configurar un provider

El bloque `provider` configura el comportamiento del provider: región, endpoint, opciones por defecto…

```hcl title="providers.tf"
provider "aws" {
  region = "eu-west-1"

  # Etiquetas que se añaden a todos los recursos que lo admiten.
  default_tags {
    tags = {
      Proyecto     = "tienda"
      GestionadoPor = "terraform"
    }
  }
}
```

Si un provider no necesita configuración (`random`, `local`), puedes omitir el bloque. Los argumentos de cada provider están documentados en su página del Registry.

### Credenciales: nunca en el código

**Jamás** escribas credenciales en un `.tf`: acabarían en Git y en el estado. Todos los providers serios aceptan credenciales por otras vías, por orden de preferencia:

1. **Identidades temporales del entorno**: roles de IAM en la máquina o el pipeline, OIDC desde GitHub Actions o GitLab CI, *workload identity* en Kubernetes. No hay secretos que guardar.
2. **Variables de entorno**: `AWS_ACCESS_KEY_ID`/`AWS_SECRET_ACCESS_KEY`, `ARM_CLIENT_ID`, `GOOGLE_CREDENTIALS`…
3. **Archivos de perfil** de la CLI del proveedor (`~/.aws/credentials`, con `profile = "..."` en el provider).

En el laboratorio, las credenciales falsas y el endpoint de Moto llegan precisamente por variables de entorno definidas en `docker-compose.yml`. Por eso el bloque `provider "aws"` del curso no contiene ningún secreto.

## Varias configuraciones del mismo provider

A veces necesitas el mismo provider con configuraciones distintas: dos regiones, dos cuentas, dos clústeres. Para eso existe el meta-argumento **`alias`**:

```hcl
# Configuración por defecto (sin alias)
provider "aws" {
  region = "us-east-1"
}

# Configuración adicional
provider "aws" {
  alias  = "europa"
  region = "eu-west-1"
}

resource "aws_s3_bucket" "america" {
  bucket = "datos-america"          # usa la configuración por defecto
}

resource "aws_s3_bucket" "europa" {
  provider = aws.europa             # elige la configuración con alias
  bucket   = "datos-europa"
}
```

- La configuración **sin alias** es la predeterminada: la usan todos los recursos que no indiquen otra.
- Los recursos eligen otra configuración con el meta-argumento `provider = <NOMBRE>.<ALIAS>`, sin comillas.
- Los módulos reciben configuraciones con alias mediante el argumento `providers` (módulo 11).

::: tip Novedad del provider de AWS 6
Desde la versión 6.0, casi todos los recursos de AWS aceptan el argumento `region`, que sobrescribe la región del provider. Para desplegar en varias regiones ya no necesitas un alias por región: `region = "eu-west-1"` en el propio recurso. Los alias siguen siendo necesarios para usar **cuentas o credenciales distintas**, y en otros providers.
:::

## Funciones de los providers

Desde Terraform 1.8, los providers pueden ofrecer **funciones propias** además de recursos. Se invocan con el prefijo `provider::<nombre>::`:

```hcl
locals {
  partes = provider::aws::arn_parse("arn:aws:iam::123456789012:role/admin")
  cuenta = local.partes.account_id   # "123456789012"
}
```

Consulta la sección *Functions* de cada provider en el Registry para ver cuáles ofrece.

## Comandos relacionados

| Comando | Qué hace |
|---|---|
| `terraform providers` | Árbol de providers que requiere la configuración (y sus módulos). |
| `terraform version` | Versión de Terraform y de los providers instalados. |
| `terraform init -upgrade` | Actualiza providers dentro de las restricciones. |
| `terraform providers lock` | Registra hashes de varias plataformas en el lock file. |
| `terraform providers schema -json` | Esquema completo de los providers en JSON. |

::: note Caché de providers
Cada proyecto descarga sus providers en su propia carpeta `.terraform`. El de AWS ocupa cientos de megas, así que el laboratorio define `TF_PLUGIN_CACHE_DIR` para compartir una caché entre todos los labs. En tu equipo puedes hacer lo mismo con esa variable o con `plugin_cache_dir` en `~/.terraformrc`.
:::

::: exam
Muy preguntado: el significado exacto de `~>`, que el lock file **sí** se versiona en Git, que `init -upgrade` es la forma de actualizar providers, que sin `source` se asume el namespace `hashicorp`, y cómo se usa `alias` con el meta-argumento `provider`.
:::

## Laboratorio: providers reales

::: lab labs/04-providers
Dos providers a la vez: Docker crea un nginx real que verás en tu navegador, y AWS (simulado) crea un bucket en cada una de dos regiones usando un alias.
:::

```tree
labs/04-providers/
├── versions.tf    # required_providers: docker y aws
├── providers.tf   # docker + dos configuraciones de aws
├── docker.tf      # imagen y contenedor nginx
├── aws.tf         # un bucket por región
└── outputs.tf
```

**1. Inicializa y observa la resolución de versiones.**

```console
$ lab go 04
$ terraform init
- Finding kreuzwerker/docker versions matching "~> 4.7"...
- Finding hashicorp/aws versions matching "~> 6.0"...
$ terraform providers
$ grep -A2 'provider "' .terraform.lock.hcl
```

**2. Aplica y comprueba los resultados.**

```console
$ terraform apply
Apply complete! Resources: 4 added, 0 changed, 0 destroyed.

Outputs:
buckets = {
  "curso-04-america" = "us-east-1"
  "curso-04-europa" = "eu-west-1"
}
url_web = "http://localhost:8081"
```

Abre **http://localhost:8081** en tu navegador: es un nginx real que corre en tu Docker. Compruébalo también desde la terminal y mira los buckets en el AWS simulado:

```console
$ docker ps --filter label=curso=terraform
$ aws s3api list-buckets --query 'Buckets[].Name'
$ aws s3api get-bucket-location --bucket curso-04-europa
```

**3. Prueba las restricciones de versión.** En `versions.tf`, cambia la versión de docker a `"~> 3.0"` y ejecuta `terraform init`:

```console
$ terraform init
Error: Failed to query available provider packages
kreuzwerker/docker: locked provider registry.terraform.io/kreuzwerker/docker
4.7.0 does not match configured version constraint ~> 3.0; must use terraform
init -upgrade to allow selection of new versions
```

Terraform se niega: la versión del lock file no cumple la nueva restricción, y nunca cambia de versión sin que se lo pidas. Ejecuta `terraform init -upgrade` y observa que *baja* a la última 3.x (el nombre `-upgrade` es engañoso: significa "vuelve a elegir versión"). Ejecuta `terraform plan`: aquí las dos versiones mayores son compatibles con el código, pero no siempre es así, y por eso cualquier salto de versión mayor se valida con un plan antes de aplicarlo. Restaura `"~> 4.7"` y ejecuta `terraform init -upgrade` de nuevo.

**4. Experimenta con una función de provider.**

```console
$ terraform console
> provider::aws::arn_parse("arn:aws:s3:::curso-04-europa")
> exit
```

**5. Destruye.**

```console
$ terraform destroy
```

:::: challenge
Crea un tercer bucket `curso-04-asia` en la región `ap-southeast-1` **sin crear un nuevo alias**, y añádelo al output `buckets`.

::: solution
Con el provider de AWS 6 basta con el argumento `region` en el propio recurso:

```hcl
resource "aws_s3_bucket" "asia" {
  region = "ap-southeast-1"
  bucket = "curso-04-asia"
}
```

Y en el output: `(aws_s3_bucket.asia.bucket) = aws_s3_bucket.asia.region`. Los paréntesis alrededor de la clave indican que es una expresión y no un nombre literal. La solución completa está en `labs/04-providers/solucion/`.
:::
::::

```quiz
? La restricción version = "~> 5.4" admite…
- Solo la versión 5.4.0
- Cualquier versión 5.4.x, pero no 5.5
+ Cualquier versión >= 5.4 y < 6.0
- Cualquier versión >= 5.4, incluida la 6.0
> ~> solo deja crecer el último número indicado. Con 5.4, puede crecer el 4 (5.5, 5.9…), pero no el 5.

? Usas el recurso docker_container pero no declaras el provider en required_providers. ¿Qué pasa en terraform init?
- Terraform detecta automáticamente kreuzwerker/docker
+ Terraform busca hashicorp/docker, que no existe, y el init falla
- El init funciona pero el plan falla
- Terraform usa la última versión de Docker instalada en el equipo
> Sin source explícito, Terraform asume el namespace hashicorp. Declara siempre tus providers.

? ¿Cuál es el propósito de .terraform.lock.hcl?
- Evitar que dos personas ejecuten apply a la vez
+ Fijar la versión exacta y los hashes de cada provider para que todos usen los mismos
- Guardar las credenciales de los providers
- Registrar qué recursos se han creado
> El lock file registra versiones y checksums de providers. El bloqueo de ejecuciones concurrentes es cosa del backend (state locking).

? Tienes dos bloques provider "aws", uno de ellos con alias = "backup". ¿Cómo hace un recurso para usar el segundo?
- provider = "aws.backup"
+ provider = aws.backup
- alias = "backup"
- region = aws.backup
> El meta-argumento provider recibe una referencia sin comillas: <nombre>.<alias>.

? Estás escribiendo un módulo reutilizable que usarán otros equipos. ¿Qué restricción de versión es más adecuada para el provider?
- = 6.12.0, para máxima estabilidad
- ~> 6.12.0
+ >= 6.0 (solo un mínimo)
- Ninguna restricción
> Los módulos reutilizables deben ser permisivos (un mínimo) para poder combinarse. El módulo raíz y su lock file fijan la versión concreta.

? ¿Cuál es la forma más segura de pasar credenciales a un provider en un pipeline de CI?
- Escribirlas en providers.tf
- Ponerlas en terraform.tfvars y subirlo a Git
+ Usar identidades temporales (por ejemplo OIDC o roles) o, en su defecto, variables de entorno
- Pasarlas como outputs
> Las credenciales nunca deben estar en el código ni en el estado. Lo ideal son credenciales temporales sin secretos almacenados.
```
