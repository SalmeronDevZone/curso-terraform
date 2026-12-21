---
title: Errores frecuentes
summary: Los mensajes de error que más verás con Terraform, qué los provoca y cómo resolverlos, ordenados por la fase en la que aparecen.
---

Antes de buscar un error, lee el mensaje entero: Terraform suele indicar el archivo, la línea y la expresión exacta, y muchas veces propone la solución. Si no basta, vuelve a ejecutar con `TF_LOG=DEBUG` (módulo 16).

## Inicialización

### Module not installed / Missing required provider

```text
Error: Module not installed
  This module is not yet installed. Run "terraform init" to install all modules required by this configuration.
```

**Causa:** has añadido un módulo, un proveedor o has cambiado el `source` o la `version` después del último `init`.
**Solución:** `terraform init`. Si has subido la versión de algo que ya estaba instalado, `terraform init -upgrade`.

### Locked provider does not match configured version constraint

```text
Error: Failed to query available provider packages
  locked provider registry.terraform.io/kreuzwerker/docker 4.7.0 does not match configured
  version constraint ~> 3.0; must use terraform init -upgrade to allow selection of new versions
```

**Causa:** el lock file fija una versión que ya no cumple la restricción de `required_providers`.
**Solución:** `terraform init -upgrade`, que elige una versión válida y actualiza `.terraform.lock.hcl`. Revisa y versiona el lock file actualizado.

### Duplicate required providers configuration

```text
Error: Duplicate required providers configuration
  A module may have only one required providers configuration.
```

**Causa:** hay dos bloques `required_providers` en el mismo módulo, aunque estén en archivos distintos.
**Solución:** junta todos los proveedores en un único bloque `terraform { required_providers { ... } }`.

### Backend initialization required

```text
Error: Backend initialization required, please run "terraform init"
  Reason: Initial configuration of the requested backend "s3"
```

**Causa:** has añadido o cambiado el bloque `backend`.
**Solución:** `terraform init`. Si ya había estado, decide entre `-migrate-state` (llevarlo al nuevo backend) y `-reconfigure` (empezar de cero con el nuevo).

### Variables not allowed

```text
Error: Variables not allowed
  on backend.tf line 3, in terraform:
   3:     bucket = var.bucket_estado
```

**Causa:** los bloques `backend` se configuran antes de evaluar variables.
**Solución:** usa configuración parcial: deja el argumento fuera del bloque y pásalo con `terraform init -backend-config=backend.hcl`.

## Sintaxis y validación

### Reference to undeclared resource / input variable

```text
Error: Reference to undeclared resource
  A managed resource "aws_s3_bucket" "dato" has not been declared in the root module.
```

**Causa:** una errata en el nombre, o el objeto está en otro módulo.
**Solución:** corrige el nombre. Desde fuera de un módulo, sus recursos solo son accesibles a través de sus outputs (`module.red.vpc_id`).

### Unsupported argument / Missing required argument

```text
Error: Unsupported argument
  An argument named "nombre" is not expected here.
```

**Causa:** el argumento no existe en ese recurso o bloque (o falta uno obligatorio).
**Solución:** consulta la documentación del recurso en el Registry para la versión del proveedor que usas. Los argumentos cambian entre versiones mayores.

### Unsupported attribute

```text
Error: Unsupported attribute
  This object does not have an attribute named "ip".
```

**Causa:** el atributo no existe, o pertenece a un bloque anidado que es una lista.
**Solución:** comprueba el nombre en la sección *Attributes Reference*. Los bloques anidados se indexan: `docker_container.web.ports[0].external`.

### Invalid index

```text
Error: Invalid index
    │ local.config is object with 2 attributes
    │ local.entorno is "default"
  The given key does not identify an element in this collection value.
```

**Causa:** la clave no existe en el mapa o el índice está fuera de la lista. Clásico con `terraform.workspace` en el workspace `default`.
**Solución:** añade la clave, cambia de workspace o usa `lookup(mapa, clave, valor_por_defecto)` si de verdad quieres un valor por defecto.

### Inconsistent conditional result types

```text
Error: Inconsistent conditional result types
  The true and false result expressions must have consistent types.
```

**Causa:** las dos ramas de `condicion ? a : b` devuelven tipos incompatibles (por ejemplo, un objeto y una cadena).
**Solución:** haz que ambas ramas devuelvan el mismo tipo, por ejemplo con `tostring()`, o usa `null` en lugar de un valor vacío de otro tipo.

### Invalid value for variable

```text
Error: Invalid value for variable
  El nombre debe tener 3-63 caracteres: minúsculas, números y guiones.
```

**Causa:** una regla `validation` de la variable ha rechazado el valor.
**Solución:** el mensaje lo ha escrito quien hizo el módulo: corrige el valor según indica.

### No value for required variable

```text
Error: No value for required variable
  The root module input variable "token_api" is not set, and has no default value.
```

**Causa:** la variable no tiene `default` y no le has dado valor.
**Solución:** pásala con `-var`, en un `.tfvars` o con `TF_VAR_token_api`. En pipelines, usa `-input=false` para que falle en lugar de quedarse esperando.

### Cycle

```text
Error: Cycle: aws_security_group.a, aws_security_group.b
```

**Causa:** dos o más objetos se referencian entre sí, directa o indirectamente.
**Solución:** rompe el ciclo separando la parte mutua en otro recurso (por ejemplo, reglas de seguridad como recursos independientes) o revisa los `depends_on`. `terraform graph` ayuda a ver el ciclo.

## Plan

### Invalid count argument / Invalid for_each argument

```text
Error: Invalid for_each argument
  The "for_each" map includes keys derived from resource attributes that cannot be
  determined until apply, and so Terraform cannot determine the full set of keys
  that will identify the instances of this resource.
```

**Causa:** `count` o las claves de `for_each` dependen de valores que solo se conocen tras crear otro recurso (un ID, una IP).
**Solución:** construye las claves a partir de valores conocidos en el plan (variables, nombres fijos) y deja los valores desconocidos para `each.value`. Como último recurso, aplica primero la dependencia con `-target`.

### Attempt to get attribute from null value

```text
Error: Attempt to get attribute from null value
    │ local.actual is null
```

**Causa:** accedes a un atributo de algo que vale `null` (un `lookup` sin resultado, un recurso con `count = 0`…).
**Solución:** comprueba el valor antes (`x != null ? x.attr : ...`) o usa `try(x.attr, valor_por_defecto)`.

### El plan nunca queda limpio (diferencia perpetua)

```text
  ~ redrive_policy = jsonencode( # whitespace changes
Plan: 0 to add, 1 to change, 0 to destroy.
```

**Causa:** el proveedor devuelve el valor con otro formato del que escribiste (mayúsculas, orden, espacios, valores por defecto), u otro recurso gestiona el mismo atributo.
**Solución:** escribe el valor tal como lo devuelve la API, actualiza el proveedor (suelen ser fallos corregidos) o, si otro recurso lo gestiona, usa `ignore_changes` en este.

### Saved plan is stale

```text
Error: Saved plan is stale
  The given plan file can no longer be applied because the state was changed by
  another operation after the plan was created.
```

**Causa:** alguien aplicó otro cambio entre tu `plan -out` y tu `apply`.
**Solución:** genera un plan nuevo y revísalo de nuevo. Es una protección, no un fallo.

## Apply

### Ya existe (AlreadyExists, BucketAlreadyOwnedByYou, EntityAlreadyExists…)

```text
Error: creating S3 Bucket (curso-13-legado): BucketAlreadyOwnedByYou
```

**Causa:** el objeto ya existe fuera de este estado: creado a mano, por otro estado o por otro workspace con el mismo nombre.
**Solución:** si debe gestionarlo esta configuración, impórtalo con un bloque `import`. Si es de otro entorno, incluye el entorno o `terraform.workspace` en el nombre.

### Instance cannot be destroyed

```text
Error: Instance cannot be destroyed
  Resource aws_s3_bucket.datos has lifecycle.prevent_destroy set, but the plan
  calls for this resource to be destroyed.
```

**Causa:** el plan destruiría (o sustituiría) un recurso con `prevent_destroy = true`.
**Solución:** si la destrucción no era intencionada, busca qué cambio provoca la sustitución (`# forces replacement`). Si lo es, quita `prevent_destroy` en un cambio revisado.

### BucketNotEmpty

```text
Error: deleting S3 Bucket (curso-13-legado): BucketNotEmpty
```

**Causa:** el bucket contiene objetos (o versiones antiguas) y Terraform no borra datos que no gestiona.
**Solución:** vacíalo antes. En buckets de prueba, `force_destroy = true` permite a Terraform vaciarlo. Nunca lo actives en buckets con datos importantes.

### Provider produced inconsistent result after apply

```text
Error: Provider produced inconsistent result after apply
  When applying changes to aws_xxx.yyy, provider produced an unexpected new value.
  This is a bug in the provider, which should be reported in the provider's own issue tracker.
```

**Causa:** un fallo del proveedor: la API devolvió algo distinto de lo previsto.
**Solución:** vuelve a ejecutar `plan` (el recurso suele haberse creado), actualiza el proveedor y, si persiste, busca o abre un *issue* en su repositorio.

### Error en un provisioner y recurso tainted

```text
Error: local-exec provisioner error
  Error running command 'echo comprobando... && exit 1': exit status 1.
```

**Causa:** el comando del provisioner ha fallado. El recurso queda creado pero marcado como *tainted*.
**Solución:** corrige el comando; el siguiente `apply` sustituirá el recurso. Si la tarea es opcional, usa `on_failure = continue`.

## Estado y backend

### Error acquiring the state lock

```text
Error: Error acquiring the state lock
  Lock Info:
    ID:        6a9e5c1d-...
    Operation: OperationTypeApply
    Who:       ana@portatil
```

**Causa:** otra operación tiene el estado bloqueado, o una ejecución interrumpida dejó el bloqueo huérfano.
**Solución:** espera, o usa `-lock-timeout=5m`. Si estás **seguro** de que nadie más está trabajando (mira el campo `Who` y pregunta), libéralo con `terraform force-unlock ID`.

### El estado está dañado o no se puede leer

```text
Error: Failed to load state: Unsupported state file format
Error refreshing state: state data in S3 does not have the expected content.
```

**Causa:** el estado se modificó fuera de Terraform o una escritura se interrumpió. El segundo mensaje es típico del bloqueo antiguo con DynamoDB, que guarda una suma de comprobación del estado.
**Solución:** recupera una versión anterior del estado desde el versionado del bucket (módulo 10) tras hacer una copia de la actual. Por eso el bucket del estado siempre debe tener versionado.

### Resource already managed by Terraform

```text
Error: Resource already managed by Terraform
  Terraform is already managing a remote object for aws_s3_bucket.legado.
```

**Causa:** intentas importar en una dirección que ya tiene un objeto en el estado.
**Solución:** comprueba con `terraform state list`. Si quieres sustituir el objeto gestionado por otro, primero `removed` o `state rm`. Ten en cuenta que Terraform **no** detecta que importes el mismo objeto real en dos direcciones distintas: revísalo tú.

## El entorno del curso

### Cannot connect to the Docker daemon

```text
Error: Error pinging Docker server: Cannot connect to the Docker daemon at unix:///var/run/docker.sock
```

**Causa:** el contenedor del laboratorio no tiene acceso al socket de Docker.
**Solución:** comprueba que Docker está en marcha y que `docker-compose.yml` monta `/var/run/docker.sock`. En Docker Desktop para macOS, activa *Settings → Advanced → Allow the default Docker socket to be used*. Ejecuta `lab check`.

### Port is already allocated

```text
Error: Unable to start container: ... Bind for 0.0.0.0:8115 failed: port is already allocated
```

**Causa:** otro proceso o contenedor de tu equipo usa ese puerto.
**Solución:** averigua cuál con `docker ps --format '{{.Names}} {{.Ports}}'`. Si es de un laboratorio anterior, destrúyelo o ejecuta `lab docker-clean`. Si es de otra aplicación, cambia el puerto en la configuración del laboratorio.

### No valid credential sources / connection refused contra AWS

**Causa:** las variables `AWS_ENDPOINT_URL`, `AWS_ACCESS_KEY_ID` y `AWS_SECRET_ACCESS_KEY` no llegan a Terraform, o Moto no está en marcha.
**Solución:** ejecuta los comandos dentro de la terminal del curso (que ya las define) y comprueba Moto con `lab check`. Si has vaciado Moto con `lab aws-reset`, recuerda que tus estados siguen creyendo que los recursos existen: usa `terraform apply -refresh-only` o borra el estado local con `lab clean`.

### Failed to query available provider packages (sin red)

**Causa:** el contenedor no puede llegar a `registry.terraform.io` (sin Internet, proxy corporativo, DNS).
**Solución:** comprueba la conexión con `lab check`. Detrás de un proxy, define `HTTPS_PROXY` en el servicio `lab` de `docker-compose.yml`. Los proveedores ya descargados se reutilizan desde la caché del curso (`TF_PLUGIN_CACHE_DIR`).
