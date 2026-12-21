---
title: Workspaces y múltiples entornos
short: Entornos
stage: estado
duration: 50
lab: 12-entornos
summary: Desplegar la misma infraestructura en desarrollo, preproducción y producción sin duplicar código ni mezclar estados, con workspaces o con un directorio por entorno.
objectives:
  - Usar los workspaces de la CLI y la variable terraform.workspace
  - Saber dónde guarda cada backend el estado de cada workspace
  - Organizar un proyecto con un directorio por entorno y módulos compartidos
  - Elegir la estrategia adecuada según el aislamiento que necesites
---

Casi ningún proyecto tiene un solo entorno. Lo habitual es tener al menos **desarrollo**, **preproducción** y **producción**: la misma arquitectura, con diferencias de tamaño, número de réplicas, dominios o cuentas. El reto es doble: **no duplicar código** (para que los entornos no diverjan) y **no mezclar estados** (para que un `destroy` en desarrollo jamás toque producción).

## Qué cambia entre entornos

| Aspecto | Desarrollo | Producción |
|---|---|---|
| Tamaño | Instancias pequeñas | Instancias dimensionadas para la carga |
| Réplicas | 1 | 3 o más, en varias zonas |
| Protección | Se destruye y recrea a menudo | `prevent_destroy`, copias de seguridad, borrado protegido |
| Credenciales | Cuenta o suscripción de pruebas | Cuenta separada con acceso restringido |
| Cambios | Cualquiera puede aplicar | Solo el pipeline, tras revisión |

Lo que **no** debería cambiar es la estructura: si producción tiene un balanceador y dos subredes, desarrollo también. Las diferencias se expresan con **valores**, no con código distinto.

## Workspaces de la CLI

Un **workspace** es un estado con nombre dentro de un mismo backend. La configuración es la misma; lo que cambia es el estado contra el que se ejecuta. Todo directorio empieza en el workspace `default`.

```console
$ terraform workspace new dev        # crea el workspace y cambia a él
$ terraform workspace new prod
$ terraform workspace list
  default
  dev
* prod
$ terraform workspace select dev     # cambia de workspace
$ terraform workspace show           # imprime el actual
dev
$ terraform workspace select -or-create staging
$ terraform workspace delete staging
```

Dentro del código, `terraform.workspace` devuelve el nombre del workspace actual. Con él se eligen los valores de cada entorno:

```hcl title="main.tf"
locals {
  config = {
    dev  = { puerto = 8092, reinicio = "no" }
    prod = { puerto = 8093, reinicio = "unless-stopped" }
  }

  actual = local.config[terraform.workspace]
}

resource "docker_container" "web" {
  name    = "web-${terraform.workspace}"
  restart = local.actual.reinicio
  # ...
}
```

El nombre del workspace también debe formar parte de los **nombres de los recursos**. Si no, `dev` y `prod` intentarán crear un contenedor o un bucket con el mismo nombre y el segundo fallará.

::: tip Selecciona el workspace sin comandos
La variable de entorno `TF_WORKSPACE=prod` selecciona el workspace sin ejecutar `select`, algo muy útil en pipelines. En la terminal del curso, el prompt muestra entre corchetes el workspace actual en cualquier carpeta inicializada.
:::

### Dónde se guarda cada estado

| Backend | Workspace `default` | Workspace `dev` |
|---|---|---|
| `local` | `terraform.tfstate` | `terraform.tfstate.d/dev/terraform.tfstate` |
| `s3` con `key = "app/terraform.tfstate"` | `app/terraform.tfstate` | `env:/dev/app/terraform.tfstate` |

En S3, el prefijo `env:` se cambia con el argumento `workspace_key_prefix`. No todos los backends admiten varios workspaces, aunque los principales (`s3`, `azurerm`, `gcs`, `pg`, `kubernetes`) sí lo hacen.

### Las limitaciones de los workspaces

Los workspaces son cómodos, pero su aislamiento es débil:

- **Mismo backend y mismas credenciales.** Quien puede aplicar en `dev` puede aplicar en `prod`. No sirven para separar cuentas con permisos distintos.
- **Mismo código a la vez.** No puedes probar un cambio en `dev` mientras `prod` sigue con la versión anterior: lo que hay en la carpeta se aplica al workspace que tengas seleccionado.
- **El entorno no se ve en el código.** Nada en los archivos te dice en qué workspace estás. Un `terraform destroy` con el workspace equivocado es un error clásico.

La propia documentación de Terraform lo advierte: los workspaces de la CLI **no son adecuados** cuando los entornos necesitan credenciales o controles de acceso distintos. Encajan bien para copias **temporales** e idénticas: un entorno por rama para probar un cambio, o una copia para una demo.

::: warning No confundas los dos tipos de workspace
En **HCP Terraform**, un *workspace* es otra cosa: una unidad completa con su configuración, su estado, sus variables, sus permisos y su historial de ejecuciones. Se parece mucho más a «un directorio por entorno» que a los workspaces de la CLI.
:::

## Un directorio por entorno

La alternativa más extendida en equipos es dar a cada entorno **su propio módulo raíz**. El código común vive en módulos, y cada entorno solo contiene la llamada al módulo, sus valores y su backend:

```tree
infra/
├── modulos/
│   └── app/              # el código real, una sola vez
│       ├── main.tf
│       ├── variables.tf
│       └── outputs.tf
└── entornos/
    ├── dev/
    │   ├── main.tf       # module "app" { source = "../../modulos/app" ... }
    │   └── backend.tf    # key = "dev/app/terraform.tfstate"
    └── prod/
        ├── main.tf       # misma llamada, otros valores
        └── backend.tf    # key = "prod/app/terraform.tfstate"
```

```hcl title="entornos/prod/main.tf"
module "app" {
  source = "../../modulos/app"

  entorno  = "prod"
  puerto   = 8096
  replicas = 2
}
```

Cada entorno es independiente: su propio `init`, su propio estado y, si quieres, su propio proveedor configurado con otra cuenta o con otro rol (`assume_role`). Para aplicar en producción hay que estar **en la carpeta de producción**, lo que hace mucho más difícil equivocarse.

```mermaid
flowchart LR
  M["modulos/app"]
  D["entornos/dev"] -->|"source"| M
  P["entornos/prod"] -->|"source"| M
  D --> SD[("estado dev")]
  P --> SP[("estado prod")]
```

### Promocionar cambios entre entornos

Si los módulos viven en otro repositorio (o en un registro), cada entorno puede fijar **su propia versión**:

```hcl
# entornos/dev/main.tf
source = "git::https://github.com/empresa/modulos.git//app?ref=v1.5.0"

# entornos/prod/main.tf
source = "git::https://github.com/empresa/modulos.git//app?ref=v1.4.2"
```

El flujo de trabajo queda así: publicas `v1.5.0`, la usas primero en `dev`, la validas y después cambias la referencia en `prod`. Cada paso es un cambio pequeño y revisable en Git.

### La variante con tfvars

Un punto intermedio es un solo módulo raíz con un archivo de variables y una configuración de backend por entorno:

```console
$ terraform init -backend-config=entornos/prod.hcl -reconfigure
$ terraform apply -var-file=entornos/prod.tfvars
```

Evita duplicar archivos, pero tiene un riesgo: combinar el backend de un entorno con las variables de otro. Si usas esta variante, encapsula los comandos en un script o en el pipeline para que nadie los escriba a mano.

## Cómo elegir

| | Workspaces de la CLI | Directorio por entorno |
|---|---|---|
| Duplicación de código | Ninguna | Mínima (solo llamadas a módulos) |
| Aislamiento del estado | Mismo backend, distinta clave | Backend y credenciales independientes |
| Versiones distintas por entorno | No | Sí, fijando la versión del módulo |
| Riesgo de equivocarse de entorno | Alto | Bajo: el entorno es la carpeta |
| Encaja con | Copias temporales e idénticas | Entornos permanentes de un equipo |

Para entornos permanentes, la recomendación general es **un directorio por entorno** (o un workspace de HCP Terraform por entorno) y, a ser posible, **una cuenta de nube por entorno**.

::: deep Herramientas que reducen la repetición
Cuando hay muchos entornos y regiones, los archivos `backend.tf` y las llamadas casi idénticas empiezan a repetirse. **Terragrunt** es un envoltorio muy popular que genera esa configuración común (backend, proveedores, entradas) a partir de una jerarquía de carpetas. En HCP Terraform, las **Stacks** abordan el mismo problema: definen los componentes una vez y los despliegan en varios entornos. Ninguno es necesario para empezar: domina primero los módulos y el directorio por entorno.
:::

::: exam
Suele aparecer: qué es el workspace `default` y que no se puede borrar, qué devuelve `terraform.workspace`, que todos los workspaces de la CLI comparten backend y configuración, la diferencia con los workspaces de HCP Terraform, y en qué carpeta guarda el backend local los estados de cada workspace (`terraform.tfstate.d`).
:::

## Laboratorio: dos estrategias, dos entornos

::: lab labs/12-entornos
Desplegarás `dev` y `prod` de dos maneras: con workspaces de la CLI y con un directorio por entorno. Después compararás el resultado.
:::

```tree
labs/12-entornos/
├── workspaces/           # un código, un estado por workspace
│   └── main.tf
└── directorios/
    ├── modulos/app/      # módulo común
    └── entornos/
        ├── dev/          # 1 réplica  → :8094
        └── prod/         # 2 réplicas → :8096 y :8097
```

**1. El workspace `default` no tiene configuración.**

```console
$ lab go 12
$ cd workspaces
$ terraform init
$ terraform plan
Error: Invalid index
    │ local.entorno is "default"
```

El mapa `local.config` no tiene la clave `default`, así que el plan falla. Es justo lo que queremos: nada se despliega en un entorno sin configurar.

**2. Despliega `dev` y `prod`.**

```console
$ terraform workspace new dev
$ terraform apply
$ terraform workspace new prod
$ terraform apply
$ terraform workspace list
```

Abre http://localhost:8092 y http://localhost:8093: cada página muestra su workspace. Fíjate también en el prompt de la terminal.

**3. Mira dónde están los estados.**

```console
$ ls terraform.tfstate.d/
dev  prod
$ terraform state list
$ terraform workspace select dev
$ terraform state list
```

Los dos workspaces tienen los mismos recursos en estados distintos. Cambia el color de `prod` en `local.config` y ejecuta `terraform plan` en `dev`: verás *No changes*. Ahora selecciona `prod` y repite el plan. El mismo archivo produce resultados distintos según el workspace seleccionado, y eso es justo lo que lo hace peligroso.

**4. Ahora con directorios.**

```console
$ cd ../directorios/entornos/dev
$ terraform init && terraform apply
$ cd ../prod
$ terraform init && terraform apply
$ docker ps --filter name=curso-12 --format '{{.Names}}  {{.Ports}}'
```

Cada carpeta es un módulo raíz con su propio estado. Para aplicar en producción hay que estar en `entornos/prod`, y el código deja claro qué valores tiene cada entorno.

**5. Limpia.** En cada carpeta (`prod`, `dev` y, en `workspaces`, en los dos workspaces) ejecuta `terraform destroy`. Después borra los workspaces:

```console
$ cd /workspace/labs/12-entornos/workspaces
$ terraform workspace select default
$ terraform workspace delete dev
$ terraform workspace delete prod
```

Si un workspace aún tiene recursos, `delete` se niega a borrarlo: es otra protección para no perder el estado de lo desplegado.

:::: challenge
Añade un entorno `staging` con las dos estrategias: en `workspaces` debe publicarse en el puerto 8095, y en `directorios` en el 8098 con una réplica. ¿Qué tuviste que tocar en cada caso?

::: solution
**Workspaces:** una entrada más en el mapa y un workspace nuevo.

```hcl
staging = { puerto = 8095, color = "#0d4d3a", reinicio = "no" }
```

```console
$ terraform workspace new staging && terraform apply
```

**Directorios:** una carpeta nueva que llama al mismo módulo.

```console
$ cp -r entornos/dev entornos/staging
$ rm -rf entornos/staging/.terraform* entornos/staging/terraform.tfstate*
$ sed -i 's/"dev"/"staging"/; s/8094/8098/' entornos/staging/main.tf
$ cd entornos/staging && terraform init && terraform apply
```

Con workspaces el cambio es más corto, pero modifica un archivo que comparten todos los entornos. Con directorios añades una carpeta y no tocas nada de `dev` ni de `prod`. Acuérdate de no copiar el estado: por eso se borran `.terraform` y `terraform.tfstate*` tras la copia.
:::
::::

```quiz
? Acabas de ejecutar terraform init en una carpeta nueva. ¿En qué workspace estás?
- En ninguno hasta que ejecutes terraform workspace new
+ En default
- En dev
- En el que indique la variable environment
> Todo directorio inicializado empieza en default, que además no se puede borrar.

? Con el backend local, ¿dónde se guarda el estado del workspace prod?
- En terraform.tfstate, en una sección llamada prod
- En .terraform/prod.tfstate
+ En terraform.tfstate.d/prod/terraform.tfstate
- En env:/prod/terraform.tfstate
> El workspace default usa terraform.tfstate; los demás, terraform.tfstate.d/<nombre>/. El prefijo env:/ es el que usa el backend S3.

? ¿Qué expresión devuelve el nombre del workspace actual?
- var.workspace
- local.workspace
+ terraform.workspace
- path.workspace
> terraform.workspace se usa para elegir valores por entorno y para dar nombres únicos a los recursos.

? El equipo de seguridad exige que producción use credenciales distintas y que solo el pipeline pueda aplicarla. ¿Qué estrategia encaja mejor?
- Workspaces de la CLI, uno por entorno
+ Un directorio (módulo raíz) por entorno con su propio backend y proveedor
- Un único estado con todos los entornos
- Variables con valores por defecto distintos
> Los workspaces de la CLI comparten backend y credenciales. Un módulo raíz por entorno permite backends, cuentas y permisos independientes.

? ¿Qué diferencia hay entre un workspace de la CLI y un workspace de HCP Terraform?
- Ninguna, son el mismo concepto
+ El de HCP Terraform es una unidad completa con su configuración, estado, variables y permisos; el de la CLI solo separa el estado
- El de la CLI permite permisos distintos y el de HCP Terraform no
- El de HCP Terraform solo existe para el workspace default
> En HCP Terraform, un workspace se parece más a un directorio por entorno que a un workspace de la CLI.

? Dos workspaces crean un bucket con el nombre fijo "logs-empresa". ¿Qué ocurre al aplicar el segundo?
- Terraform comparte el bucket entre ambos estados
- Terraform añade un sufijo automáticamente
+ Falla, porque el nombre ya existe: hay que incluir terraform.workspace en el nombre
- El segundo workspace sobrescribe el primero
> Los workspaces separan estados, no espacios de nombres en la nube. Los nombres únicos son responsabilidad tuya.
```
