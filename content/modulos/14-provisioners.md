---
title: Provisioners y acciones
short: Provisioners
stage: profesional
duration: 45
lab: 14-provisioners
summary: Ejecutar comandos locales y remotos durante el ciclo de vida de un recurso, entender por qué son el último recurso y conocer las alternativas modernas.
objectives:
  - Usar los provisioners local-exec, remote-exec y file con un bloque connection
  - Controlar cuándo se ejecutan (creación o destrucción) y qué pasa si fallan
  - Usar terraform_data para acciones que no pertenecen a ningún recurso
  - Elegir la alternativa adecuada (cloud-init, imágenes, recursos nativos, acciones)
---

Terraform describe el **estado deseado** de la infraestructura, pero a veces hace falta **ejecutar algo**: copiar un archivo a un servidor recién creado, lanzar un script, avisar a un sistema externo. Para eso existen los **provisioners**. Son útiles, pero rompen el modelo declarativo, y la documentación oficial los presenta como **el último recurso**. En este módulo aprenderás a usarlos bien y, sobre todo, cuándo no usarlos.

## Por qué son el último recurso

| Problema | Consecuencia |
|---|---|
| No aparecen en el plan | `terraform plan` no dice qué comandos se ejecutarán ni con qué resultado. |
| Solo se ejecutan al crear | Si cambias el comando, no se vuelve a ejecutar: el plan dice *No changes*. |
| Sin detección de deriva | Si alguien deshace en el servidor lo que hizo el script, Terraform no se entera. |
| Requieren conectividad | `remote-exec` necesita red y credenciales hasta la máquina desde donde se ejecuta Terraform. |
| Un fallo deja el recurso a medias | El recurso existe, pero queda marcado como *tainted* y se sustituirá en el siguiente `apply`. |

Antes de escribir un provisioner, pregúntate si existe una forma declarativa de conseguir lo mismo. Casi siempre la hay (lo verás al final del módulo).

## Los tres provisioners

Los provisioners se declaran **dentro** de un bloque `resource` y se ejecutan en orden, justo después de crear el recurso.

### local-exec

Ejecuta un comando en la máquina **donde corre Terraform**:

```hcl
resource "terraform_data" "registro" {
  input = docker_container.servidor.name

  provisioner "local-exec" {
    command = "echo \"desplegado $SERVIDOR\" >> despliegues.log"

    environment = {
      SERVIDOR = self.output
    }
  }
}
```

- `command`: el comando. En Linux se ejecuta con `/bin/sh -c`; con `interpreter` puedes cambiarlo (`["bash", "-c"]`, `["python3", "-c"]`, `["PowerShell", "-Command"]`).
- `environment`: variables de entorno para el comando. Es mejor que interpolar valores directamente en `command`, sobre todo si son sensibles, porque el comando aparece completo en la salida.
- `working_dir`: el directorio de trabajo.

### file y remote-exec

`file` copia archivos o directorios a la máquina remota y `remote-exec` ejecuta comandos en ella. Ambos necesitan un bloque `connection` que indique cómo llegar:

```hcl title="main.tf"
resource "docker_container" "servidor" {
  # ...

  connection {
    type        = "ssh"
    host        = "host.docker.internal"
    port        = 2214
    user        = "curso"
    private_key = tls_private_key.ssh.private_key_openssh
    timeout     = "2m"
  }

  provisioner "file" {
    source      = "${path.module}/scripts/configurar.sh"
    destination = "/config/configurar.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "sh /config/configurar.sh '${var.mensaje}'",
      "cat /config/estado.txt",
    ]
  }
}
```

`remote-exec` acepta `inline` (lista de comandos), `script` (un script local que copia y ejecuta) o `scripts` (varios). El bloque `connection` admite `type = "ssh"` o `"winrm"` (Windows), y con `bastion_host` puedes llegar a máquinas privadas a través de un servidor de salto. En la nube, `host` suele ser `self.public_ip` o `self.private_ip`.

::: note El objeto self
Dentro de un provisioner o de un bloque `connection`, `self` se refiere al recurso que los contiene. Es obligatorio usarlo en lugar de `aws_instance.web.public_ip`: referenciar el propio recurso por su nombre crearía un ciclo.
:::

## Cuándo se ejecutan y qué pasa si fallan

```mermaid
flowchart LR
  A["Crear el recurso"] --> B{"¿Provisioners OK?"}
  B -->|"sí"| C["Recurso creado"]
  B -->|"no, on_failure = fail"| D["Recurso tainted"]
  B -->|"no, on_failure = continue"| C
  D --> E["El siguiente apply lo sustituye"]
```

**Al crear (por defecto).** Se ejecutan una sola vez, cuando se crea el recurso. Ni las actualizaciones *in-place* ni los cambios en el propio provisioner los vuelven a lanzar.

**Al destruir.** Con `when = destroy` se ejecutan justo antes de destruir el recurso:

```hcl
provisioner "local-exec" {
  when    = destroy
  command = "echo \"retirado $SERVIDOR\" >> despliegues.log"

  environment = {
    SERVIDOR = self.output
  }
}
```

Un provisioner de destrucción **solo puede usar `self`** (y `count.index` o `each.key`): cuando se ejecuta, el resto de objetos podría no existir ya. Además, si borras el bloque `resource` entero, su provisioner desaparece con él y no llega a ejecutarse. Para ese caso, un bloque `removed` puede llevar sus propios provisioners de destrucción:

```hcl
removed {
  from = terraform_data.registro

  provisioner "local-exec" {
    when    = destroy
    command = "echo retirado >> despliegues.log"
  }
}
```

**Si fallan.** Por defecto (`on_failure = fail`), el `apply` se detiene con error y el recurso queda **tainted**: existe, pero Terraform no se fía de él y lo sustituirá en el siguiente `apply`.

```plan
  # terraform_data.comprobacion is tainted, so must be replaced
-/+ resource "terraform_data" "comprobacion" {

Plan: 1 to add, 0 to change, 1 to destroy.
```

Con `on_failure = continue`, Terraform ignora el error y sigue. Úsalo solo para tareas realmente opcionales, como una notificación.

## terraform_data: acciones sin recurso

Muchas veces el comando no pertenece a ningún recurso concreto: registrar un despliegue, invalidar una caché, ejecutar una migración. Para eso está `terraform_data`, un recurso integrado en Terraform (no necesita proveedor) que no crea nada fuera del estado:

```hcl
resource "terraform_data" "registro" {
  # Si cambia cualquiera de estos valores, se sustituye y sus provisioners
  # se vuelven a ejecutar.
  triggers_replace = [
    docker_container.servidor.id,
    filesha256("${path.module}/scripts/configurar.sh"),
  ]

  # Valor arbitrario que se guarda en el estado y se expone como output.
  input = docker_container.servidor.name
}
```

- `triggers_replace`: cualquier valor. Cuando cambia, el recurso se sustituye, con lo que vuelve a ejecutar sus provisioners. Es la forma de decir «vuelve a ejecutar esto si cambia aquello».
- `input` / `output`: guarda un valor y lo devuelve en `output`. Útil para que los provisioners de destrucción tengan datos (vía `self.output`) y para usarlo con `replace_triggered_by`, como en el módulo 8.

::: tip Si ves null_resource
Antes de Terraform 1.4, lo mismo se hacía con `null_resource` del proveedor `hashicorp/null`, con un argumento `triggers`. Sigue funcionando y lo encontrarás en mucho código, pero `terraform_data` es la opción recomendada. Puedes migrar sin volver a ejecutar nada con un bloque `moved` de `null_resource` a `terraform_data`: es el reto de este módulo.
:::

## Las alternativas

| Quieres… | Mejor que un provisioner |
|---|---|
| Configurar una máquina al arrancar | **cloud-init** o `user_data`: la nube ejecuta el script en el primer arranque, sin conexión SSH desde Terraform. |
| Que la máquina arranque ya configurada | **Imágenes preconstruidas** con Packer (infraestructura inmutable): para cambiar algo, se crea una imagen nueva y se sustituye la máquina. |
| Instalar y mantener software en muchos servidores | Una herramienta de **gestión de configuración** (Ansible, Chef, Puppet) que se ejecuta después de Terraform. |
| Subir un archivo a un bucket | El recurso nativo `aws_s3_object`, en lugar de `aws s3 cp` en un `local-exec`. |
| Crear un archivo local | `local_file`, que aparece en el plan y detecta si alguien lo modifica. |
| Ejecutar contenedores | Kubernetes, ECS, Docker… declarados con su proveedor, como en este curso. |

Regla práctica: si existe un **recurso** que hace lo que quieres, úsalo. Un recurso aparece en el plan, detecta la deriva y se puede importar, mover y destruir con las herramientas que ya conoces.

::: deep Acciones: operaciones visibles en el plan
Terraform 1.14 añadió las **acciones** (bloques `action`): operaciones que implementa un proveedor (invocar una función Lambda, invalidar una caché de CDN, ejecutar un comando…) y que, a diferencia de los provisioners, **aparecen en el plan**:

```hcl
action "local_command" "saludo" {
  config {
    command   = "echo"
    arguments = ["hola desde una acción"]
  }
}

resource "terraform_data" "despliegue" {
  input = var.version

  lifecycle {
    action_trigger {
      events  = [after_create, after_update]
      actions = [action.local_command.saludo]
    }
  }
}
```

```console
$ terraform plan
Plan: 1 to add, 0 to change, 0 to destroy. Actions: 1 to invoke.
$ terraform apply -invoke=action.local_command.saludo
```

Se disparan con eventos del ciclo de vida de un recurso o a mano con `-invoke`. Cada proveedor decide qué acciones ofrece: consulta su documentación en el Registry.
:::

## Seguridad

- **Los comandos aparecen en la salida.** No interpoles secretos en `command` ni en `inline`; pásalos con `environment` o léelos dentro del script desde un gestor de secretos.
- **Las claves de conexión acaban en el estado** si las generas con Terraform (como `tls_private_key` en el laboratorio). En un proyecto real, usa claves existentes, el agente SSH (`agent = true`) o accesos sin clave (SSM Session Manager en AWS, por ejemplo).
- **`local-exec` ejecuta código en tu máquina o en el runner del pipeline** con sus credenciales. Revisa los módulos de terceros que usan provisioners antes de ejecutarlos.

::: exam
Aparecen con frecuencia: que los provisioners son el último recurso, la diferencia entre `local-exec` y `remote-exec`, para qué sirve `connection` y `self`, `when = destroy`, el comportamiento por defecto ante un fallo (*tainted*) frente a `on_failure = continue`, y que `terraform_data` sustituye a `null_resource`.
:::

## Laboratorio: configurar un servidor por SSH

::: lab labs/14-provisioners
Desplegarás un contenedor con un servidor SSH, lo configurarás con `file` y `remote-exec`, anotarás cada despliegue con `local-exec` y comprobarás en la práctica las limitaciones de los provisioners.
:::

```tree
labs/14-provisioners/
├── main.tf               # servidor SSH + provisioners + terraform_data
├── scripts/
│   └── configurar.sh     # se ejecuta dentro del servidor
├── legado.tf.ejemplo     # para el reto
└── solucion/legado.tf
```

**1. Despliega y observa los provisioners.**

```console
$ lab go 14
$ terraform init
$ terraform apply
docker_container.servidor: Provisioning with 'file'...
docker_container.servidor: Provisioning with 'remote-exec'...
docker_container.servidor (remote-exec): Connected!
docker_container.servidor (remote-exec): mensaje:  Configurado por Terraform
terraform_data.registro: Provisioning with 'local-exec'...
$ cat despliegues.log
```

Fíjate en que el plan previo al `apply` no decía nada de esos comandos.

**2. Entra en el servidor.** Guarda la clave privada (es un laboratorio: en un proyecto real nunca la sacarías del estado así) y conéctate:

```console
$ terraform output -raw ssh
$ terraform state pull | jq -r '.resources[] | select(.type=="tls_private_key") | .instances[0].attributes.private_key_openssh' > clave.pem
$ chmod 600 clave.pem
$ ssh -i clave.pem -p 2214 -o StrictHostKeyChecking=no curso@host.docker.internal cat /config/estado.txt
$ rm clave.pem
```

Si tu terminal no tiene `ssh`, usa `docker exec curso-14-servidor cat /config/estado.txt`.

**3. Cambia el provisioner y comprueba que no pasa nada.**

```console
$ terraform plan -var 'mensaje=Versión 2'
No changes. Your infrastructure matches the configuration.
```

El mensaje es solo un argumento del provisioner, y los provisioners no forman parte del estado deseado. Para volver a ejecutarlo habría que sustituir el servidor (`terraform apply -replace=docker_container.servidor -var 'mensaje=Versión 2'`).

**4. Usa el disparador de terraform_data.** Añade una línea de comentario al final de `scripts/configurar.sh` y planifica:

```console
$ echo "# cambio" >> scripts/configurar.sh
$ terraform apply
  # terraform_data.registro must be replaced
$ cat despliegues.log
```

El hash del script forma parte de `triggers_replace`, así que `terraform_data.registro` se sustituye: se ejecuta el provisioner de destrucción (`retirado`) y luego el de creación (`desplegado`). El servidor, en cambio, no se ha tocado: el script nuevo **no** se ha ejecutado en él.

**5. Provoca un fallo.** Crea `fallo.tf`:

```hcl title="fallo.tf"
resource "terraform_data" "comprobacion" {
  provisioner "local-exec" {
    command = "echo comprobando... && exit 1"
  }
}
```

```console
$ terraform apply
Error: local-exec provisioner error
$ terraform plan
  # terraform_data.comprobacion is tainted, so must be replaced
```

Añade `on_failure = continue` dentro del provisioner y aplica de nuevo: ahora el `apply` termina bien. Borra `fallo.tf` y aplica para eliminar el recurso.

**6. Destruye y revisa el registro.**

```console
$ terraform destroy
$ cat despliegues.log
```

La última línea (`retirado`) la escribió el provisioner `when = destroy`.

:::: challenge
Despliega el laboratorio de nuevo. Añade el proveedor `hashicorp/null` (`~> 3.2`) a `required_providers`, copia `legado.tf.ejemplo` como `legado.tf` y aplica: verás la línea `aviso enviado` en el registro. Ahora migra `null_resource.aviso` a `terraform_data` **sin que el aviso se vuelva a enviar**.

::: solution
Sustituye el contenido de `legado.tf` por la versión con `terraform_data` y un bloque `moved` (está en `solucion/legado.tf`):

```hcl title="legado.tf"
resource "terraform_data" "aviso" {
  triggers_replace = {
    servidor = docker_container.servidor.id
  }

  provisioner "local-exec" {
    command = "echo \"$(date +%T)  aviso enviado\" >> despliegues.log"
  }
}

moved {
  from = null_resource.aviso
  to   = terraform_data.aviso
}
```

```console
$ terraform plan
  # null_resource.aviso has moved to terraform_data.aviso
Plan: 0 to add, 0 to change, 0 to destroy.
$ terraform apply && tail -1 despliegues.log
```

`triggers` pasa a llamarse `triggers_replace`, con el mismo valor. Como el recurso se mueve y no se crea, el provisioner no vuelve a ejecutarse. Después puedes quitar `null` de `required_providers`.
:::
::::

```quiz
? Cambias el comando de un provisioner remote-exec de un recurso ya creado. ¿Qué muestra terraform plan?
- El recurso se actualizará in-place
- El provisioner se ejecutará de nuevo
+ No changes: los provisioners solo se ejecutan al crear el recurso
- Un error de validación
> Los provisioners no forman parte del estado deseado. Para volver a ejecutarlos hay que sustituir el recurso.

? Un provisioner de creación falla con la configuración por defecto. ¿En qué estado queda el recurso?
- Se destruye automáticamente
- Queda creado y sin marcas
+ Queda creado pero marcado como tainted, y se sustituirá en el siguiente apply
- Terraform reintenta el provisioner indefinidamente
> El valor por defecto es on_failure = fail. Con on_failure = continue el error se ignora.

? ¿Qué puede referenciar un provisioner con when = destroy?
- Cualquier recurso de la configuración
- Solo variables
+ Solo self (y count.index o each.key)
- Solo data sources
> Al destruir, otros objetos podrían no existir ya. Por eso los datos necesarios se guardan en el propio recurso, por ejemplo en terraform_data.input.

? Necesitas que un script local se vuelva a ejecutar cada vez que cambie un archivo de configuración. ¿Qué es lo más adecuado?
+ Un terraform_data con triggers_replace que incluya filesha256 del archivo y un provisioner local-exec
- Un local-exec dentro de un data source
- Ejecutar terraform apply -refresh-only
- Usar on_failure = continue
> Cuando cambia el hash, terraform_data se sustituye y sus provisioners se ejecutan de nuevo.

? ¿Qué diferencia hay entre local-exec y remote-exec?
- local-exec es para Linux y remote-exec para Windows
+ local-exec se ejecuta en la máquina donde corre Terraform; remote-exec, en el recurso remoto mediante una conexión SSH o WinRM
- remote-exec no necesita bloque connection
- No hay diferencia, son alias
> remote-exec y file necesitan un bloque connection que indique cómo llegar a la máquina.

? Quieres que una instancia en la nube arranque con un servidor web instalado. ¿Qué alternativa es preferible a remote-exec?
- local-exec con un bucle de ssh
- null_resource
+ cloud-init (user_data) o una imagen preconstruida con Packer
- Un bloque check
> Ambas evitan que Terraform necesite conexión y credenciales hasta la máquina, y la imagen preconstruida además hace la infraestructura inmutable.
```
