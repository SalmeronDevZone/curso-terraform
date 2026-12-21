---
title: El estado de Terraform
short: El estado
stage: estado
duration: 70
lab: 09-estado
summary: Qué guarda el archivo de estado y por qué es imprescindible, cómo detecta Terraform la deriva y cómo manipular el estado con seguridad cuando hace falta.
objectives:
  - Explicar para qué sirve el estado y qué contiene
  - Detectar y resolver deriva con plan, -refresh-only y -replace
  - Inspeccionar y modificar el estado con los subcomandos de terraform state
  - Proteger el estado sabiendo que contiene secretos en texto plano
---

El estado es la pieza de Terraform que más confunde a quien empieza y la que más problemas causa en equipos que no la entienden. No es un detalle de implementación: es la **memoria** de Terraform, y sin ella no podría saber qué objetos reales corresponden a tu código. Este módulo abre el archivo de estado y te enseña a trabajar con él; el siguiente, a guardarlo de forma segura y compartida.

## Por qué existe el estado

Imagina que Terraform no guardara nada. Tu código dice `resource "aws_s3_bucket" "datos"`. ¿Cómo sabría si ese bucket ya existe? ¿Buscando uno con el mismo nombre? No todos los recursos tienen nombre único, muchos se identifican por un ID que asigna el proveedor (`vpc-21a0b79b…`), y la configuración puede cambiar de nombre en cualquier momento.

El estado resuelve cuatro problemas:

1. **Correspondencia con el mundo real.** Asocia cada dirección de tu código (`aws_vpc.principal`) con el ID del objeto real (`vpc-21a0b79b634c9338d`).
2. **Metadatos.** Guarda información que no está en el código, como las dependencias de recursos que ya has borrado del código (para destruirlos en el orden correcto) o el provider que creó cada recurso.
3. **Rendimiento.** En infraestructuras grandes, el estado actúa como caché de atributos. Con `-refresh=false` se puede planificar sin consultar miles de recursos.
4. **Sincronización.** Cuando varias personas trabajan sobre la misma infraestructura, el estado compartido y su bloqueo evitan que se pisen (módulo 10).

## Qué contiene

Por defecto el estado es un archivo JSON llamado `terraform.tfstate` en la carpeta del proyecto. Es legible, aunque **nunca debes editarlo a mano**:

```json title="terraform.tfstate (resumido)"
{
  "version": 4,
  "terraform_version": "1.17.3",
  "serial": 7,
  "lineage": "3f1c2b0e-8d6a-4c1e-9f2a-6e7d1b2c3a4f",
  "outputs": {
    "password_db": { "value": "Xk2p9QmV7rT4nB8wLs1a", "type": "string", "sensitive": true }
  },
  "resources": [
    {
      "mode": "managed",
      "type": "aws_s3_bucket",
      "name": "datos",
      "provider": "provider[\"registry.terraform.io/hashicorp/aws\"]",
      "instances": [
        {
          "schema_version": 0,
          "attributes": {
            "id": "curso-09-datos",
            "arn": "arn:aws:s3:::curso-09-datos",
            "bucket": "curso-09-datos",
            "region": "us-east-1"
          },
          "dependencies": []
        }
      ]
    }
  ]
}
```

| Campo | Significado |
|---|---|
| `serial` | Se incrementa con cada cambio del estado. Permite detectar versiones antiguas. |
| `lineage` | Identificador único asignado al crear el estado. Impide mezclar estados de proyectos distintos. |
| `outputs` | Los valores de salida del módulo raíz. |
| `resources` | Cada recurso y data source, con todos sus atributos tal y como los devolvió el provider. |
| `mode` | `managed` para recursos, `data` para data sources. |
| `dependencies` | Las dependencias registradas, necesarias para destruir en orden. |

::: danger El estado contiene secretos
Fíjate en `password_db`: el estado guarda **en texto plano** contraseñas generadas, claves privadas, tokens y cualquier valor marcado como `sensitive`. Trátalo como un secreto: nunca en Git, almacenamiento cifrado con acceso restringido, y auditoría de quién lo lee.
:::

## Refresh: comparar con la realidad

Antes de calcular un plan, Terraform **refresca** el estado: pregunta a cada provider cómo está realmente cada recurso y actualiza su copia en memoria. Después compara tres cosas:

```mermaid
flowchart LR
  R["Realidad<br/>APIs"] -- refresh --> S["Estado<br/>actualizado"]
  S --> D{"Diferencias con<br/>el código"}
  C["Código<br/>.tf"] --> D
  D --> P["Plan"]
```

Si alguien ha modificado un recurso fuera de Terraform, el refresh lo descubre. Esa diferencia entre lo que describe el código y lo que existe se llama **deriva** (*drift*).

### Cómo reaccionar ante la deriva

Cuando el plan muestra cambios que tú no has hecho en el código, alguien ha tocado la infraestructura a mano. Tienes tres opciones:

| Situación | Qué hacer |
|---|---|
| El cambio manual fue un error | `terraform apply`: Terraform **revierte** la realidad a lo que dice el código. |
| El cambio manual es correcto y debe quedarse | **Actualiza el código** para reflejarlo y aplica (no habrá cambios). |
| Quieres actualizar el estado sin tocar nada real | `terraform apply -refresh-only`. |

**`-refresh-only`** crea un plan que solo actualiza el estado con lo que hay en la realidad, sin proponer cambios en la infraestructura. Es útil para registrar cambios conocidos (por ejemplo, recursos borrados a mano) y para revisar qué ha cambiado:

```console
$ terraform plan -refresh-only
Note: Objects have changed outside of Terraform

Terraform detected the following changes made outside of Terraform since the
last "terraform apply" which may have affected this plan:

  # docker_container.web has been deleted
  - resource "docker_container" "web" {
      - name = "curso-09-web" -> null
    }
```

::: note terraform refresh
El antiguo comando `terraform refresh` está obsoleto: actualiza el estado sin mostrarte nada ni pedir confirmación. Usa `terraform apply -refresh-only`, que hace lo mismo pero enseñándote antes los cambios.
:::

### Forzar el reemplazo de un recurso

A veces un recurso funciona mal aunque su configuración sea correcta (un servidor corrupto, un contenedor bloqueado). Para recrearlo sin cambiar el código:

```console
$ terraform apply -replace=docker_container.web
```

Sustituye al antiguo `terraform taint`, que marcaba el recurso en el estado para reemplazarlo en el siguiente apply. `-replace` es mejor porque muestra el plan antes de actuar.

## Inspeccionar el estado

Nunca abras el JSON para buscar algo: usa los comandos de lectura.

```console
$ terraform state list
aws_s3_bucket.datos
aws_s3_bucket_versioning.datos
docker_container.web
docker_image.nginx
random_password.db

$ terraform state list 'docker_*'
$ terraform state show docker_container.web
$ terraform show                     # todo el estado, legible
$ terraform show -json | jq '.values.root_module.resources[].address'
$ terraform state pull | jq .serial  # el estado crudo, esté donde esté
```

`terraform state pull` funciona igual con estado local o remoto, por eso es la forma recomendada de obtener el JSON completo.

## Modificar el estado

Hay situaciones legítimas en las que necesitas cambiar el estado sin tocar la infraestructura. Para eso existen subcomandos que hacen el cambio de forma segura (con copia de seguridad y respetando el bloqueo):

| Comando | Para qué |
|---|---|
| `terraform state mv ORIGEN DESTINO` | Cambiar la dirección de un recurso: renombrarlo o moverlo a un módulo. |
| `terraform state rm DIRECCIÓN` | Olvidar un recurso: Terraform deja de gestionarlo, pero **no lo destruye**. |
| `terraform import DIRECCIÓN ID` | Añadir al estado un objeto que ya existe (módulo 13). |
| `terraform state replace-provider A B` | Cambiar el provider de los recursos (por ejemplo, tras una migración de namespace). |
| `terraform state push archivo` | Sobrescribir el estado remoto. Peligroso: último recurso. |
| `terraform force-unlock ID` | Liberar un bloqueo que quedó huérfano (módulo 10). |

### Renombrar un recurso

Si cambias el nombre local de un recurso en el código (`web` → `principal`), Terraform no sabe que es el mismo: planificará destruir `docker_container.web` y crear `docker_container.principal`. Para evitarlo:

```console
$ terraform state mv docker_container.web docker_container.principal
Move "docker_container.web" to "docker_container.principal"
Successfully moved 1 object(s).
```

::: tip Prefiere los bloques moved
`state mv` cambia el estado **en el momento**, fuera de cualquier revisión, y tus compañeros no se enteran. Un bloque `moved` en el código hace lo mismo como parte del plan, queda en Git y se revisa en el *pull request*. Lo verás en el módulo 13. Usa `state mv` solo cuando no haya alternativa.
:::

### Dejar de gestionar un recurso

`terraform state rm` saca un recurso del estado sin destruirlo. El objeto sigue existiendo, pero Terraform se olvida de él. Útil para traspasar un recurso a otra configuración. Si el bloque sigue en el código, el siguiente plan querrá **crearlo de nuevo**. El equivalente declarativo es el bloque `removed` (módulo 13).

::: warning Antes de modificar el estado
1. Haz una copia: `terraform state pull > copia-$(date +%s).tfstate`.
2. Asegúrate de que nadie más está aplicando cambios.
3. Ejecuta `terraform plan` después: debe mostrar exactamente lo que esperas (normalmente, *No changes*).
:::

## Bloqueo del estado

Si dos personas ejecutan `apply` a la vez sobre el mismo estado, el resultado es imprevisible: ambas leen el serial 7, ambas escriben el 8 y uno de los dos cambios se pierde, o peor, el estado queda corrupto. Para impedirlo, Terraform **bloquea el estado** durante cualquier operación que pueda escribirlo.

Con estado local, el bloqueo es un archivo `.terraform.tfstate.lock.info` que existe mientras dura la operación. Con estado remoto, cada backend implementa su propio mecanismo (módulo 10). Si alguien intenta operar mientras el estado está bloqueado:

```console
$ terraform apply
╷
│ Error: Error acquiring the state lock
│
│ Lock Info:
│   ID:        6a4d6c1e-...
│   Operation: OperationTypeApply
│   Who:       ana@portatil
╵
```

`-lock-timeout=5m` hace que Terraform espere en lugar de fallar al instante.

::: exam
Muy preguntado: el propósito del estado (mapear código y realidad, metadatos, rendimiento), que contiene secretos en texto plano, qué hace `-refresh-only` y por qué sustituye a `terraform refresh`, que `-replace` sustituye a `taint`, y la diferencia entre `state rm` (olvidar) y `destroy` (eliminar).
:::

## Laboratorio: dentro del estado

::: lab labs/09-estado
Un contenedor, un bucket con versionado y una contraseña generada. Inspeccionarás el estado, provocarás deriva modificando recursos por fuera de Terraform y practicarás los comandos de manipulación.
:::

**1. Crea los recursos e inspecciona.**

```console
$ lab go 09
$ terraform init && terraform apply
$ terraform state list
$ terraform state show aws_s3_bucket_versioning.datos
$ terraform state pull | jq '{serial, lineage, terraform_version}'
```

**2. Encuentra el secreto.** La contraseña es `sensitive`, pero:

```console
$ terraform output password_db
$ terraform state pull | jq -r '.resources[] | select(.type=="random_password") | .instances[0].attributes.result'
```

**3. Deriva en Docker.** Borra el contenedor como lo haría alguien "arreglando" algo a mano:

```console
$ docker rm -f curso-09-web
$ terraform plan
```

El refresh detecta que el contenedor ya no existe y el plan propone crearlo. Aplica para volver al estado deseado.

**4. Deriva en AWS.** Suspende el versionado del bucket por fuera de Terraform:

```console
$ aws s3api put-bucket-versioning --bucket curso-09-datos --versioning-configuration Status=Suspended
$ terraform plan
  ~ resource "aws_s3_bucket_versioning" "datos" {
      ~ versioning_configuration {
          ~ status = "Suspended" -> "Enabled"
        }
    }
```

Ahora prueba la otra opción: acepta el cambio en el estado con `terraform apply -refresh-only` y vuelve a planificar. Como el código sigue diciendo `Enabled`, Terraform aún quiere cambiarlo: `-refresh-only` actualiza el estado, no el código. Ejecuta `terraform apply` para restaurar el versionado.

**5. Renombra un recurso.** En `main.tf`, cambia `resource "docker_container" "web"` por `resource "docker_container" "principal"` y ejecuta `terraform plan`: verás un destroy y un create. Ahora:

```console
$ terraform state mv docker_container.web docker_container.principal
$ terraform plan
No changes. Your infrastructure matches the configuration.
```

**6. Olvida y recupera.**

```console
$ terraform state rm aws_s3_bucket_versioning.datos aws_s3_bucket.datos
$ aws s3 ls                      # el bucket sigue existiendo
$ terraform plan                 # quiere crearlo de nuevo… y fallaría porque ya existe
$ terraform import aws_s3_bucket.datos curso-09-datos
$ terraform import aws_s3_bucket_versioning.datos curso-09-datos
$ terraform plan
```

**7. Fuerza un reemplazo y destruye.**

```console
$ terraform apply -replace=docker_container.principal
$ terraform destroy
```

Cuando termines, deja el código como estaba (`web` en lugar de `principal`).

::::: challenge
Mira el archivo `terraform.tfstate.backup` después de cualquier apply. ¿Qué `serial` tiene comparado con `terraform.tfstate`? ¿Para qué sirve?

::: solution
```console
$ jq .serial terraform.tfstate terraform.tfstate.backup
```

El backup tiene un serial menor: es una copia del estado tal y como estaba antes de la última operación que lo modificó (un apply puede escribir el estado varias veces, así que la diferencia no siempre es 1). Es tu salvavidas con estado local si algo sale mal. Con un backend remoto, este papel lo cumple el **versionado** del almacenamiento (por ejemplo, el versionado del bucket S3), como verás en el módulo 10.
:::
:::::

```quiz
? ¿Cuál de estas NO es una función del estado de Terraform?
- Asociar cada recurso del código con el objeto real que representa
- Guardar metadatos como las dependencias de recursos eliminados del código
+ Guardar el código fuente de la configuración para poder recuperarlo
- Mejorar el rendimiento actuando como caché de atributos
> El estado guarda la correspondencia y los atributos de los recursos, no el código .tf, que vive en tu repositorio.

? Alguien cambió a mano un recurso y quieres que el estado refleje la realidad sin modificar ninguna infraestructura. ¿Qué ejecutas?
- terraform refresh -auto-approve
- terraform apply -replace
+ terraform apply -refresh-only
- terraform state push
> -refresh-only actualiza el estado con la realidad mostrando antes los cambios. terraform refresh hace lo mismo pero sin revisión y está obsoleto.

? ¿Qué hace terraform state rm aws_s3_bucket.logs?
- Destruye el bucket y lo elimina del estado
+ Elimina el bucket del estado sin destruirlo; Terraform deja de gestionarlo
- Elimina el bucket del código
- Marca el bucket para reemplazarlo
> state rm solo afecta al estado. El objeto real sigue existiendo.

? Un servidor funciona mal y quieres recrearlo sin cambiar el código. ¿Cuál es la forma recomendada?
- terraform taint y después terraform apply
+ terraform apply -replace=DIRECCIÓN
- terraform state rm y después terraform apply
- terraform destroy y después terraform apply
> -replace sustituye a taint y muestra el plan del reemplazo antes de aplicarlo.

? ¿Por qué no se debe subir terraform.tfstate a Git?
- Porque es binario y Git no lo admite
+ Porque contiene secretos en texto plano y no permite bloqueo ni trabajo concurrente seguro
- Porque Terraform lo regenera en cada plan
- Porque es demasiado grande
> El estado puede contener contraseñas y claves. Además, Git no ofrece bloqueo: dos personas podrían sobrescribirse. Se usa un backend remoto.

? ¿Qué indica el campo serial del estado?
- La versión de Terraform que lo creó
- El identificador único del proyecto
+ Un contador que se incrementa con cada cambio del estado
- El número de recursos gestionados
> serial permite saber qué copia es más reciente. lineage identifica el estado de forma única.
```
