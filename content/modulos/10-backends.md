---
title: Backends y estado remoto
short: Backends
stage: estado
duration: 60
lab: 10-backends
summary: Guardar el estado de forma segura y compartida en un backend remoto, con cifrado, versionado y bloqueo; migrar estados y compartir datos entre configuraciones.
objectives:
  - Explicar qué aporta un backend remoto frente al estado local
  - Configurar el backend S3 con bloqueo nativo, cifrado y configuración parcial
  - Resolver el arranque del backend y migrar un estado existente
  - Compartir datos entre configuraciones con terraform_remote_state y sus alternativas
---

El estado local funciona mientras trabajas solo en tu portátil. En cuanto aparece una segunda persona o un pipeline, se convierte en un problema: ¿dónde está la última versión?, ¿quién está aplicando ahora mismo?, ¿qué pasa si el disco falla? Un **backend remoto** resuelve las tres preguntas. Es lo primero que se configura en cualquier proyecto real.

## Los problemas del estado local

| Problema | Consecuencia |
|---|---|
| Vive en un solo equipo | Nadie más puede aplicar cambios con la versión correcta del estado. |
| Sin bloqueo compartido | Dos personas aplicando a la vez corrompen el estado o pierden cambios. |
| Sin historial | Un estado dañado o borrado por error no se puede recuperar. |
| Secretos en el disco | Cualquiera con acceso al portátil (o a una copia en Git) ve las contraseñas. |

Subir el estado a Git no es una solución: añade secretos al repositorio y sigue sin bloqueo, porque dos ramas pueden modificarlo a la vez.

## Qué es un backend

El **backend** determina **dónde se guarda el estado**. Se configura en el bloque `terraform` y, si no declaras ninguno, Terraform usa el backend `local` (el archivo `terraform.tfstate`).

Un buen backend remoto ofrece cuatro garantías:

1. **Almacenamiento compartido** accesible para el equipo y los pipelines.
2. **Bloqueo** (*state locking*) durante las operaciones que escriben el estado.
3. **Cifrado** en tránsito y en reposo.
4. **Versionado**, para recuperar un estado anterior.

Terraform incluye varios backends: `s3` (AWS y compatibles), `azurerm` (Azure Blob Storage), `gcs` (Google Cloud Storage), `pg` (PostgreSQL), `kubernetes`, `consul`, `http`… Además, **HCP Terraform** se configura con el bloque `cloud`, que añade ejecución remota y mucho más (lo verás al final del módulo).

## El backend S3

Es el más usado del mundo y el que practicarás en el laboratorio:

```hcl title="backend.tf"
terraform {
  backend "s3" {
    bucket       = "empresa-tfstate"
    key          = "red/terraform.tfstate"   # ruta del estado dentro del bucket
    region       = "eu-west-1"
    encrypt      = true                      # cifrado en reposo en el servidor
    use_lockfile = true                      # bloqueo nativo con un objeto .tflock
  }
}
```

- **`key`** es la ruta del objeto. Cada configuración (red, base de datos, aplicación…) usa una clave distinta en el mismo bucket.
- **`use_lockfile`** activa el **bloqueo nativo en S3**: mientras dura una operación, Terraform crea un objeto `red/terraform.tfstate.tflock` mediante una escritura condicional que falla si el objeto ya existe. Llegó en Terraform 1.10 y es estable desde la 1.11.
- **`encrypt`** cifra el objeto en el servidor. Con `kms_key_id` puedes usar una clave KMS propia.

::: note DynamoDB para el bloqueo
Hasta Terraform 1.10, el bloqueo del backend S3 necesitaba una tabla de DynamoDB (`dynamodb_table = "tf-locks"`). Esa opción está **obsoleta**: verás muchos proyectos y tutoriales que todavía la usan, pero en proyectos nuevos usa `use_lockfile`. Durante una migración puedes activar ambos a la vez.
:::

El bucket del estado merece su propia configuración de seguridad: **versionado activado**, **cifrado**, **acceso público bloqueado**, `prevent_destroy` y permisos IAM mínimos (lectura y escritura solo para quien aplica, y solo sobre las claves que necesita).

### Los backends no admiten variables

Este detalle sorprende a todo el mundo: **dentro del bloque `backend` no se pueden usar variables, locals ni ninguna expresión**. El backend se inicializa en `terraform init`, antes de evaluar el resto de la configuración.

```hcl
terraform {
  backend "s3" {
    bucket = var.bucket_estado   # ✗ Error: Variables not allowed
  }
}
```

La solución es la **configuración parcial**: dejas en el código solo lo que no cambia y pasas el resto al hacer `init`:

```hcl title="backend.tf"
terraform {
  backend "s3" {
    key = "red/terraform.tfstate"
  }
}
```

```hcl title="backend.hcl"
bucket       = "empresa-tfstate"
region       = "eu-west-1"
encrypt      = true
use_lockfile = true
```

```console
$ terraform init -backend-config=backend.hcl
$ terraform init -backend-config="bucket=empresa-tfstate" -backend-config="region=eu-west-1"
```

Es la técnica habitual para usar el mismo código con buckets distintos por entorno o por cuenta.

## El problema del huevo y la gallina

Para guardar el estado en S3, el bucket tiene que existir. Pero si quieres crearlo con Terraform… ¿dónde guardas el estado de esa configuración? Hay dos soluciones habituales:

1. Una configuración de **arranque** (*bootstrap*) mínima, con estado local, que solo crea el bucket. Su estado se guarda aparte o, una vez creado el bucket, se migra al propio bucket.
2. Crear el backend fuera de Terraform (una plantilla de CloudFormation, un script o la consola) como paso único documentado.

El laboratorio usa la primera opción.

## Migrar el estado

Cuando añades, cambias o quitas el bloque `backend`, el siguiente `init` lo detecta. Con `-migrate-state`, Terraform **copia el estado** del backend anterior al nuevo:

```console
$ terraform init -backend-config=../backend.hcl -migrate-state
Initializing the backend...
Do you want to copy existing state to the new backend?
  Pre-existing state was found while migrating the previous "local" backend to the
  newly configured "s3" backend. No existing state was found in the newly
  configured "s3" backend. Do you want to copy this state to the new "s3"
  backend? Enter "yes" to copy and "no" to start with an empty state.

  Enter a value: yes

Successfully configured the backend "s3"!
```

Tras la migración, el `terraform.tfstate` local queda vacío: puedes borrarlo. Ejecuta `terraform plan` para confirmar que todo sigue igual (*No changes*).

| Opción de init | Cuándo usarla |
|---|---|
| `-migrate-state` | Has cambiado de backend y quieres llevarte el estado. |
| `-reconfigure` | Has cambiado la configuración del backend y **no** quieres migrar nada (por ejemplo, apuntar a otro entorno). |
| `-backend-config=...` | Completar una configuración parcial. |

Para volver al estado local basta con eliminar el bloque `backend` y ejecutar `terraform init -migrate-state`.

## El bloqueo en la práctica

Con `use_lockfile`, cualquier operación que pueda escribir el estado crea el objeto `.tflock` y lo borra al terminar. Si otra persona lo intenta mientras tanto:

```console
$ terraform plan
╷
│ Error: Error acquiring the state lock
│
│ Error message: operation error S3: PutObject, https response error
│ StatusCode: 412, api error PreconditionFailed
│ Lock Info:
│   ID:        b1d3c6a0-7c1e-4b9e-8a52-0f3d2c1e9a77
│   Path:      curso-10-tfstate/red/terraform.tfstate
│   Operation: OperationTypeApply
│   Who:       root@lab
│   Version:   1.17.3
╵
```

Si un proceso muere sin liberar el bloqueo (se cae el pipeline, se cierra el portátil), el bloqueo queda huérfano. Después de **confirmar que nadie está aplicando**, se libera con el ID que muestra el error:

```console
$ terraform force-unlock b1d3c6a0-7c1e-4b9e-8a52-0f3d2c1e9a77
```

## Compartir datos entre configuraciones

En cuanto separas la infraestructura en varios estados (la red por un lado, las aplicaciones por otro), las configuraciones necesitan intercambiar datos: la aplicación necesita el ID de la VPC. Hay tres formas.

### terraform_remote_state

El data source `terraform_remote_state` lee los **outputs del módulo raíz** de otro estado:

```hcl
data "terraform_remote_state" "red" {
  backend = "s3"
  config = {
    bucket = "empresa-tfstate"
    key    = "red/terraform.tfstate"
    region = "eu-west-1"
  }
}

resource "aws_security_group" "app" {
  vpc_id = data.terraform_remote_state.red.outputs.vpc_id
}
```

Es sencillo, pero tiene dos inconvenientes: **acopla** las configuraciones (la de aplicaciones depende de los nombres de outputs de la de red) y requiere **permiso de lectura sobre el estado completo** de la otra, incluidos sus secretos, aunque solo uses un output.

### Data sources del proveedor

A menudo es mejor buscar el recurso directamente con un data source, filtrando por etiquetas o nombre:

```hcl
data "aws_vpc" "principal" {
  tags = { Name = "produccion" }
}
```

Sin acoplamiento con el estado de otro equipo y sin acceso a sus secretos.

### Un almacén de parámetros

La configuración productora publica los valores en un almacén (AWS SSM Parameter Store, Consul, Azure App Configuration) y la consumidora los lee con un data source. Es el patrón más desacoplado: el contrato son los nombres de los parámetros.

## Cómo dividir el estado

¿Un estado para toda la empresa o uno por recurso? Ninguno de los extremos funciona. Divide por **componente** y **entorno**, buscando que cada estado:

- Tenga un **radio de impacto** razonable: un error en el apply de la aplicación no debería poder tocar la red.
- Cambie a un **ritmo** parecido: la red cambia poco, las aplicaciones mucho.
- Pertenezca a **un mismo equipo**, con sus propios permisos.
- Se planifique **en poco tiempo**: miles de recursos en un estado hacen cada plan lentísimo.

```tree title="Una organización típica de claves en el bucket"
empresa-tfstate/
├── prod/red/terraform.tfstate
├── prod/datos/terraform.tfstate
├── prod/app-tienda/terraform.tfstate
├── staging/red/terraform.tfstate
└── staging/app-tienda/terraform.tfstate
```

## HCP Terraform

**HCP Terraform** (antes Terraform Cloud) es más que un backend: guarda y versiona el estado, y además **ejecuta** los planes y applies en sus propios servidores, con historial, permisos por equipo, variables y secretos gestionados, políticas, aprobaciones y conexión con tu repositorio. Se configura con el bloque `cloud`:

```hcl
terraform {
  cloud {
    organization = "mi-empresa"
    workspaces {
      name = "red-produccion"
    }
  }
}
```

Tras `terraform login`, los comandos `plan` y `apply` se ejecutan en remoto y ves su salida en tu terminal. Volveremos sobre él en el módulo 16.

::: exam
Pregunta segura: que **el bloque backend no admite variables** y cómo se usa la configuración parcial (`-backend-config`). También: qué backends soportan bloqueo, qué hace `force-unlock`, que `terraform_remote_state` solo expone **outputs del módulo raíz**, la diferencia entre `-migrate-state` y `-reconfigure`, y que el backend local es el predeterminado.
:::

## Laboratorio: estado remoto en S3

::: lab labs/10-backends
Crearás el bucket del estado, migrarás a él una configuración con estado local, comprobarás el bloqueo con dos terminales y leerás outputs de un estado desde otra configuración.
:::

```tree
labs/10-backends/
├── backend.hcl            # configuración parcial compartida
├── 00-bootstrap/          # crea el bucket del estado (estado local)
├── 01-red/                # red con estado local → migrarás a S3
│   └── backend.tf.ejemplo
├── 02-app/                # lee la red con terraform_remote_state
└── limpiar.sh
```

**1. Crea el backend.**

```console
$ lab go 10
$ cd 00-bootstrap
$ terraform init && terraform apply
```

Revisa los cuatro recursos: bucket, versionado, cifrado y bloqueo de acceso público.

**2. Crea la red con estado local.**

```console
$ cd ../01-red
$ terraform init && terraform apply
$ ls
main.tf  backend.tf.ejemplo  terraform.tfstate
```

**3. Migra el estado a S3.**

```console
$ mv backend.tf.ejemplo backend.tf
$ cat backend.tf ../backend.hcl
$ terraform init -backend-config=../backend.hcl -migrate-state
$ aws s3 ls s3://curso-10-tfstate --recursive
$ cat terraform.tfstate          # vacío: el estado ya no vive aquí
$ terraform plan                 # No changes
```

**4. Comprueba el bloqueo.** Divide la terminal en dos paneles: pulsa <kbd>Ctrl</kbd> + <kbd>b</kbd> y después <kbd>%</kbd> (puedes cambiar de panel haciendo clic). En el panel izquierdo, cambia la etiqueta `Name` de la VPC en `main.tf` y ejecuta `terraform apply`, **sin responder** a la pregunta de confirmación: Terraform mantiene el bloqueo mientras espera. En el panel derecho:

```console
$ cd /workspace/labs/10-backends/01-red
$ aws s3 ls s3://curso-10-tfstate/red/
$ terraform plan
```

Verás el objeto `terraform.tfstate.tflock` y el error *Error acquiring the state lock*. Responde `no` en el panel izquierdo y repite el `plan`: ahora funciona. Cierra el panel derecho con `exit`.

**5. Lee la red desde otra configuración.**

```console
$ cd ../02-app
$ terraform init -backend-config=../backend.hcl
$ terraform apply
Outputs:
security_group = "sg-4fafac8481edd55a7"
vpc_leida = "vpc-1a0528cc5b8f2dd55"
```

**6. Explora las versiones del estado.**

```console
$ aws s3api list-object-versions --bucket curso-10-tfstate --prefix red/ \
    --query 'Versions[].{Version:VersionId,Fecha:LastModified,Ultima:IsLatest}' --output table
```

Cada escritura del estado ha dejado una versión: así se recupera un estado dañado.

**7. Limpia en orden.** El backend se destruye el último, y un bucket versionado solo se puede borrar vacío:

```console
$ cd .. && ./limpiar.sh
```

:::: challenge
Descarga una versión **anterior** del estado de la red desde S3 y compárala con la actual usando `jq '.serial'`. ¿Cómo restaurarías esa versión si el estado actual se corrompiera?

::: solution
```console
$ V=$(aws s3api list-object-versions --bucket curso-10-tfstate --prefix red/terraform.tfstate \
      --query 'Versions[?IsLatest==`false`] | [0].VersionId' --output text)
$ aws s3api get-object --bucket curso-10-tfstate --key red/terraform.tfstate --version-id "$V" anterior.tfstate
$ jq .serial anterior.tfstate
$ terraform state pull | jq .serial
```

Para restaurarla tienes dos opciones: copiar esa versión como la más reciente en S3 (`aws s3api copy-object` con `--copy-source bucket/key?versionId=...`) o usar `terraform state push anterior.tfstate`. Terraform rechaza un `push` con un serial menor o un lineage distinto salvo que añadas `-force`: esa protección existe precisamente para no pisar un estado más nuevo por error. Antes de restaurar, haz una copia del estado actual y asegúrate de que nadie está aplicando.
:::
::::

```quiz
? Intentas escribir bucket = var.bucket_estado dentro del bloque backend "s3". ¿Qué ocurre?
- Funciona si la variable tiene un valor por defecto
+ Falla: los bloques backend no admiten variables ni expresiones; se usa configuración parcial con -backend-config
- Funciona solo con -var en terraform init
- Funciona solo con HCP Terraform
> El backend se configura en init, antes de evaluar variables. Por eso existe la configuración parcial.

? ¿Qué hace use_lockfile = true en el backend S3?
- Activa el cifrado del estado
+ Bloquea el estado con un objeto .tflock en el propio bucket mientras dura la operación
- Crea una tabla de DynamoDB para el bloqueo
- Impide borrar el bucket
> Es el bloqueo nativo de S3 (Terraform 1.10+). Sustituye a la tabla de DynamoDB, que está obsoleta.

? Has añadido un backend S3 a un proyecto que tenía estado local. ¿Qué comando lleva el estado al nuevo backend?
- terraform init -reconfigure
+ terraform init -migrate-state
- terraform state push
- terraform apply -refresh-only
> -migrate-state copia el estado del backend anterior al nuevo. -reconfigure ignora el estado anterior.

? Un pipeline se cayó a mitad de un apply y el estado sigue bloqueado. ¿Qué haces?
- Borrar el estado y volver a aplicar
+ Confirmar que nadie está aplicando y ejecutar terraform force-unlock con el ID del bloqueo
- Ejecutar terraform apply -lock=false sin más
- Esperar 24 horas a que el bloqueo caduque
> force-unlock libera un bloqueo huérfano. Úsalo solo cuando estés seguro de que ninguna operación sigue en curso.

? ¿Qué datos de otra configuración puedes leer con terraform_remote_state?
- Cualquier atributo de cualquier recurso de su estado
+ Solo los outputs de su módulo raíz
- Solo sus variables
- Los outputs de cualquiera de sus módulos hijos
> terraform_remote_state expone los outputs del módulo raíz. Aun así, requiere acceso de lectura al estado completo.

? ¿Cuál de estas características NO es necesaria en el almacenamiento de un backend remoto bien configurado?
- Versionado
- Cifrado
- Acceso restringido
+ Acceso público para que todo el equipo pueda leerlo
> El estado contiene secretos: debe ser privado, cifrado, versionado y con permisos mínimos.
```
