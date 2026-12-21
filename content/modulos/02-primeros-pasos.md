---
title: Primeros pasos con Terraform
short: Primeros pasos
stage: fundamentos
duration: 60
lab: 02-primeros-pasos
summary: La anatomía de un proyecto, el bloque terraform y cada comando del ciclo de vida explicado por dentro, con tu primer proyecto de dos recursos.
objectives:
  - Organizar los archivos de un proyecto Terraform según las convenciones habituales
  - Explicar qué hacen init, validate, fmt, plan, apply y destroy, y qué archivos generan
  - Leer un plan e interpretar sus símbolos, incluidos los valores "known after apply"
  - Guardar un plan en un archivo y aplicarlo exactamente como se revisó
---

En el módulo anterior viste el ciclo *write → init → plan → apply*. Ahora vamos a abrir cada paso para entender qué ocurre dentro. Saber qué hace `init` o por qué un plan dice *known after apply* es lo que distingue a quien copia comandos de quien entiende Terraform.

## Instalar Terraform

En este curso Terraform ya está instalado en el contenedor `lab`. Cuando lo necesites en tu equipo tienes varias opciones:

| Sistema | Instalación |
|---|---|
| macOS | `brew tap hashicorp/tap && brew install hashicorp/tap/terraform` |
| Windows | `winget install HashiCorp.Terraform` o `choco install terraform` |
| Linux (Debian/Ubuntu) | Repositorio APT oficial de HashiCorp |
| Cualquiera | Descargar el binario de [developer.hashicorp.com/terraform/install](https://developer.hashicorp.com/terraform/install) y ponerlo en el `PATH` |

Terraform es **un único binario** sin dependencias. Para alternar entre versiones en distintos proyectos se usan gestores como **tenv** o **tfenv**, que leen la versión requerida del propio proyecto.

```console
$ terraform version
Terraform v1.17.3
on linux_amd64
```

## Anatomía de un proyecto

Un proyecto de Terraform es simplemente **una carpeta con archivos `.tf`**. Esa carpeta se llama **módulo raíz** (*root module*), y es donde ejecutas los comandos.

Hay una regla fundamental: **Terraform carga todos los archivos `.tf` de la carpeta y los trata como si fueran uno solo**. El nombre de cada archivo no tiene ningún significado para Terraform; da igual dónde declares cada bloque, y el orden de los bloques tampoco importa. Los nombres sirven solo para que *las personas* encuentren las cosas. Por convención:

```tree title="Estructura habitual"
mi-proyecto/
├── versions.tf        # bloque terraform: versiones de Terraform y providers
├── providers.tf       # configuración de los providers
├── main.tf            # recursos principales
├── variables.tf       # variables de entrada
├── outputs.tf         # valores de salida
├── locals.tf          # valores calculados (opcional)
├── terraform.tfvars   # valores de las variables (opcional)
└── README.md
```

En proyectos pequeños es normal tenerlo todo en `main.tf`. Cuando crece, se divide por responsabilidad (`network.tf`, `database.tf`…). Las subcarpetas **no** se cargan automáticamente: cada carpeta es un módulo distinto (lo veremos en el módulo 11).

::: note Archivos .tf.json
Terraform también acepta configuración en JSON con la extensión `.tf.json`. Es útil cuando otra herramienta genera la configuración por programa, pero para escribir a mano siempre se usa HCL.
:::

## El bloque terraform

Todo proyecto debería empezar declarando sus requisitos en un bloque `terraform`:

```hcl title="versions.tf"
terraform {
  # Versiones de Terraform con las que funciona este código.
  required_version = ">= 1.10, < 2.0"

  # Providers que usa el proyecto: dirección de origen y versión.
  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}
```

- `required_version` hace que Terraform se niegue a ejecutarse con una versión incompatible. Evita que alguien con una versión distinta modifique el estado.
- `required_providers` declara cada provider con su **dirección de origen** (`hashicorp/random` significa `registry.terraform.io/hashicorp/random`) y una **restricción de versión**. Lo veremos a fondo en el módulo 04, incluido el operador `~>`.

En este bloque también se configura el **backend** (dónde se guarda el estado), que veremos en el módulo 10.

## terraform init

`terraform init` **prepara el directorio de trabajo**. Es el primer comando en cualquier proyecto y hay que repetirlo cada vez que añades un provider, un módulo o cambias el backend. Hace tres cosas:

1. **Inicializa el backend**: decide dónde vive el estado (por defecto, un archivo local).
2. **Descarga los módulos** referenciados en la configuración.
3. **Instala los providers**: resuelve las versiones según las restricciones, los descarga del Registry y los guarda en `.terraform/providers`.

```console
$ terraform init
Initializing the backend...
Initializing provider plugins...
- Finding hashicorp/random versions matching "~> 3.7"...
- Finding hashicorp/local versions matching "~> 2.5"...
- Installing hashicorp/random v3.9.1...
- Installing hashicorp/local v2.9.1...
Terraform has created a lock file .terraform.lock.hcl to record the provider
selections it made above.
Terraform has been successfully initialized!
```

Tras `init` aparecen dos cosas nuevas en la carpeta:

- **`.terraform/`**: providers y módulos descargados. Es una caché local: **nunca se sube a Git** y puedes borrarla cuando quieras (otro `init` la regenera).
- **`.terraform.lock.hcl`**: el **archivo de bloqueo de dependencias**. Registra la versión exacta elegida de cada provider y sus *hashes* criptográficos. **Sí se sube a Git**, para que todo el equipo y los pipelines usen exactamente las mismas versiones.

`init` es seguro: puedes ejecutarlo tantas veces como quieras. Opciones útiles:

| Opción | Para qué |
|---|---|
| `-upgrade` | Busca versiones más nuevas de providers y módulos dentro de las restricciones, y actualiza el lock file. |
| `-reconfigure` | Reconfigura el backend ignorando la configuración anterior. |
| `-migrate-state` | Mueve el estado al cambiar de backend (módulo 10). |
| `-backend=false` | Inicializa sin backend, útil para validar código en CI. |

## terraform validate y terraform fmt

Antes de planificar conviene comprobar el código:

- **`terraform validate`** comprueba que la configuración es **sintáctica y semánticamente válida**: llaves cerradas, argumentos que existen, tipos correctos, referencias a cosas declaradas. No contacta con ninguna API ni lee el estado, así que es rápido y seguro. Necesita que hayas hecho `init`, porque valida contra el esquema de los providers.
- **`terraform fmt`** reescribe los archivos con el **estilo canónico**: indentación de dos espacios, signos `=` alineados, etc. Con `-recursive` recorre las subcarpetas, y con `-check` no modifica nada pero devuelve un error si algo no está formateado, lo que es perfecto para CI.

```console
$ terraform fmt -recursive
main.tf
$ terraform validate
Success! The configuration is valid.
```

## terraform plan

`terraform plan` es el comando más importante del día a día. **No modifica nada**: calcula qué haría `apply` y te lo muestra.

Internamente:

1. Lee la configuración y el estado.
2. **Refresca**: pregunta a los providers cómo está cada recurso conocido en la realidad.
3. Compara el estado deseado con el real y construye el plan de acciones, respetando el grafo de dependencias.

Para leer un plan solo tienes que conocer sus símbolos:

| Símbolo | Acción | Cuándo ocurre |
|---|---|---|
| `+` | create | El recurso está en el código pero no existe. |
| `-` | destroy | El recurso existe pero ya no está en el código. |
| `~` | update in-place | Cambia un argumento que el provider puede modificar sin recrear. |
| `-/+` | replace | Cambia un argumento que obliga a destruir y crear de nuevo. |
| `+/-` | replace (create before destroy) | Igual, pero crea el nuevo antes de borrar el viejo (módulo 08). |
| `<=` | read | Se lee un *data source* durante el apply (módulo 05). |

```plan
Terraform will perform the following actions:

  # random_pet.mascota will be created
  + resource "random_pet" "mascota" {
      + id        = (known after apply)
      + length    = 2
      + separator = "-"
    }

  # local_file.saludo will be created
  + resource "local_file" "saludo" {
      + content  = (known after apply)
      + filename = "./salida/saludo.txt"
      + id       = (known after apply)
    }

Plan: 2 to add, 0 to change, 0 to destroy.
```

### ¿Qué significa "known after apply"?

Algunos valores no se pueden conocer hasta que el recurso existe: el ID que asigna la nube, una IP, o en este caso el nombre aleatorio que generará `random_pet`. Terraform los marca como **(known after apply)** y los propaga: como `content` del archivo depende del nombre de la mascota, también es desconocido. Cuando un plan tiene muchos valores desconocidos, revísalo con más cuidado: Terraform no puede mostrarte el resultado exacto.

### Planes guardados

Entre el `plan` y el `apply` pueden pasar cosas: otra persona aplica un cambio, alguien modifica un recurso a mano… Para garantizar que se aplica **exactamente** lo que se revisó, guarda el plan en un archivo:

```console
$ terraform plan -out=cambios.tfplan
$ terraform apply cambios.tfplan
```

Al aplicar un plan guardado, Terraform **no pide confirmación** (ya revisaste el plan) y **falla si el estado ha cambiado** desde que se generó. Es la forma correcta de trabajar en pipelines de CI/CD. El archivo `.tfplan` es binario y puede contener secretos, así que no lo subas a Git.

::: tip Lee siempre el plan
La mayoría de los desastres con Terraform ocurren por aplicar sin leer. Busca especialmente las líneas `-` y `-/+`: significan que algo **se destruirá**, y con ello sus datos.
:::

## terraform apply

`terraform apply` ejecuta los cambios. Sin argumentos, primero calcula un plan, te lo muestra y espera a que escribas `yes`:

```console
$ terraform apply
...
Plan: 2 to add, 0 to change, 0 to destroy.

Do you want to perform these actions?
  Terraform will perform the actions described above.
  Only 'yes' will be accepted to approve.

  Enter a value: yes

random_pet.mascota: Creating...
random_pet.mascota: Creation complete after 0s [id=gentle-walrus]
local_file.saludo: Creating...
local_file.saludo: Creation complete after 0s [id=2f6c1b...]

Apply complete! Resources: 2 added, 0 changed, 0 destroyed.
```

Fíjate en el orden: primero `random_pet`, después `local_file`, porque el archivo usa el nombre de la mascota. Terraform deduce este orden del código sin que se lo digas. Los recursos independientes se crean **en paralelo** (10 a la vez por defecto, ajustable con `-parallelism=N`).

Tras el apply, Terraform guarda en **`terraform.tfstate`** la correspondencia entre tu código y los objetos creados. Antes de sobrescribirlo deja una copia en `terraform.tfstate.backup`.

::: warning -auto-approve
`terraform apply -auto-approve` se salta la confirmación. Es habitual en pipelines que aplican un plan ya revisado, pero úsalo con mucho cuidado en tu terminal: no hay vuelta atrás.
:::

## terraform destroy

`terraform destroy` elimina **todos** los recursos gestionados por la configuración, en el orden inverso de dependencias. Es un alias de `terraform apply -destroy`, y también puedes previsualizarlo con `terraform plan -destroy`.

Úsalo en entornos temporales (laboratorios, entornos de pruebas por rama). En producción, para eliminar un recurso concreto, lo correcto es **borrarlo del código** y aplicar.

## Otros comandos que usarás a menudo

| Comando | Qué hace |
|---|---|
| `terraform output` | Muestra los valores de salida del estado actual. |
| `terraform show` | Muestra el estado actual (o un plan guardado) de forma legible. |
| `terraform state list` | Lista los recursos registrados en el estado. |
| `terraform console` | Consola interactiva para evaluar expresiones (módulo 03). |
| `terraform providers` | Muestra los providers que necesita la configuración y de dónde vienen. |
| `terraform -chdir=carpeta plan` | Ejecuta el comando como si estuvieras en otra carpeta. |
| `terraform -help` / `terraform plan -help` | Ayuda general o de un comando. |

## Qué subir a Git

Todo proyecto Terraform necesita un `.gitignore` como este:

```text title=".gitignore"
# Caché local de providers y módulos
.terraform/

# Estado: contiene datos sensibles y se gestiona en un backend remoto
*.tfstate
*.tfstate.*

# Planes guardados (binarios y pueden contener secretos)
*.tfplan

# Variables con secretos o datos personales
*.auto.tfvars
secret.tfvars

# Logs de depuración
crash.log
```

**Sí** se suben: todos los `.tf`, el `.terraform.lock.hcl` y los `.tfvars` sin secretos.

::: exam
Preguntas típicas: qué comando descarga providers (`init`), cuál comprueba la sintaxis sin acceder a APIs (`validate`), cuál formatea (`fmt`, y `fmt -check` para CI), qué se sube a Git (el lock file sí, `.terraform/` y el estado no) y que `destroy` equivale a `apply -destroy`.
:::

## Laboratorio: tu primer proyecto

::: lab labs/02-primeros-pasos
Un proyecto con dos providers y dos recursos dependientes. Recorrerás cada comando del ciclo de vida y explorarás los archivos que genera Terraform.
:::

```console
$ lab go 02
$ ls
README.md  main.tf
```

```hcl title="labs/02-primeros-pasos/main.tf"
terraform {
  required_version = ">= 1.10"

  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

# Genera un nombre aleatorio del estilo "gentle-walrus".
resource "random_pet" "mascota" {
  length    = 2
  separator = "-"
}

# Escribe un archivo que usa el nombre generado.
resource "local_file" "saludo" {
  filename = "${path.module}/salida/saludo.txt"
  content  = <<-EOT
    Hola, me llamo ${random_pet.mascota.id}.
    Me ha creado Terraform.
  EOT
}

output "nombre" {
  description = "Nombre aleatorio generado"
  value       = random_pet.mascota.id
}
```

**1. Inicializa y explora lo que aparece.**

```console
$ terraform init
$ ls -a
.  ..  .terraform  .terraform.lock.hcl  README.md  main.tf
$ tree .terraform -L 4
$ cat .terraform.lock.hcl
```

Observa en el lock file la versión exacta elegida de cada provider y sus `hashes`.

**2. Valida, formatea y planifica.**

```console
$ terraform validate
$ terraform fmt
$ terraform plan
```

Identifica qué valores aparecen como *known after apply* y explica por qué.

**3. Guarda el plan y aplícalo.**

```console
$ terraform plan -out=primero.tfplan
$ terraform apply primero.tfplan
$ cat salida/saludo.txt
$ terraform output nombre
```

**4. Mira el estado.**

```console
$ terraform state list
local_file.saludo
random_pet.mascota
$ terraform state show random_pet.mascota
$ head -20 terraform.tfstate
```

El estado es JSON legible. Fíjate en `serial` (se incrementa en cada cambio) y en `lineage` (identifica este estado de forma única).

**5. Provoca un reemplazo.** Cambia `length = 2` por `length = 3` y ejecuta `terraform plan`. Verás que `random_pet` se **reemplaza** (`-/+`) y, en cascada, también el archivo, porque su contenido depende del nombre. Aplica el cambio.

**6. Destruye.**

```console
$ terraform destroy
$ ls salida/ 2>/dev/null || echo "la carpeta ya no tiene el archivo"
```

:::: challenge
Añade un segundo recurso `random_integer` llamado `edad` (entre 1 y 15) y haz que el archivo diga también la edad de la mascota. Expón la edad como un nuevo output.

::: solution
```hcl
resource "random_integer" "edad" {
  min = 1
  max = 15
}

resource "local_file" "saludo" {
  filename = "${path.module}/salida/saludo.txt"
  content  = <<-EOT
    Hola, me llamo ${random_pet.mascota.id} y tengo ${random_integer.edad.result} años.
    Me ha creado Terraform.
  EOT
}

output "edad" {
  value = random_integer.edad.result
}
```

`random_integer` pertenece al provider `random`, que ya está declarado, así que no hace falta otro `init`. La solución completa está en `labs/02-primeros-pasos/solucion/`.
:::
::::

```quiz
? Tienes los recursos repartidos en network.tf, main.tf y database.tf dentro de la misma carpeta. ¿Cómo los procesa Terraform?
- Por orden alfabético de archivo, y los recursos se crean en ese orden
- Solo lee main.tf; los demás hay que importarlos
+ Carga todos los .tf de la carpeta como una única configuración; el nombre de archivo es irrelevante
- Cada archivo es un módulo independiente
> Terraform concatena todos los .tf de la carpeta. El orden de creación lo decide el grafo de dependencias, no los archivos.

? ¿Qué archivo debe subirse a Git?
- .terraform/
- terraform.tfstate
+ .terraform.lock.hcl
- primero.tfplan
> El lock file fija las versiones exactas de los providers para todo el equipo. .terraform/ es caché local; el estado y los planes pueden contener secretos.

? ¿Qué comando comprueba la sintaxis y las referencias sin contactar con ninguna API?
- terraform plan
+ terraform validate
- terraform fmt -check
- terraform init -backend=false
> validate analiza la configuración contra el esquema de los providers, sin leer estado ni llamar a APIs. fmt -check solo mira el formato.

? En un plan aparece "-/+" junto a un recurso. ¿Qué significa?
- Se modificará en el sitio
+ Se destruirá y se volverá a crear
- Se leerá durante el apply
- Se ignorará
> -/+ indica reemplazo: el cambio afecta a un argumento que no se puede actualizar en el sitio. Ojo: el objeto antiguo y sus datos desaparecen.

? ¿Por qué se usa terraform plan -out=archivo seguido de terraform apply archivo en los pipelines?
- Porque es más rápido que plan y apply por separado
+ Para garantizar que se aplica exactamente el plan revisado; si el estado cambió, el apply falla
- Porque así no se actualiza el estado
- Porque es la única forma de usar -auto-approve
> El plan guardado fija las acciones. Terraform comprueba que el estado no ha cambiado desde entonces y no vuelve a pedir confirmación.

? ¿Qué hace terraform init -upgrade?
- Actualiza Terraform a la última versión
+ Busca versiones más recientes de providers y módulos dentro de las restricciones y actualiza el lock file
- Migra el estado a un backend remoto
- Borra la carpeta .terraform
> Sin -upgrade, init respeta las versiones del lock file. Con -upgrade, elige la más nueva que cumpla las restricciones de versión.
```
