---
title: Bienvenida y laboratorio
short: Bienvenida
stage: fundamentos
duration: 25
lab: 00-bienvenida
summary: Cómo está organizado el curso, qué hay dentro del laboratorio Docker y cómo ejecutar tu primer terraform apply en menos de cinco minutos.
objectives:
  - Arrancar y detener el entorno completo del curso con Docker Compose
  - Usar la terminal integrada y editar los laboratorios desde tu editor
  - Entender qué es el AWS simulado (Moto) y para qué sirve el socket de Docker
  - Ejecutar tu primer ciclo init → plan → apply → destroy
---

Bienvenido. Este curso te lleva desde no haber escrito nunca una línea de Terraform hasta diseñar, probar y operar infraestructura con las prácticas de un equipo profesional. No hace falta experiencia previa con Terraform, pero sí soltura básica con la terminal (moverte entre carpetas, ejecutar comandos) y una idea general de qué es un servidor, una red o un contenedor.

## Cómo está organizado el curso

El temario tiene **18 módulos agrupados en cinco etapas**. Cada etapa se apoya en la anterior, así que el orden importa:

| Etapa | Módulos | Qué consigues |
|---|---|---|
| 1. Fundamentos | 00–03 | Entiendes qué problema resuelve Terraform y escribes HCL con soltura. |
| 2. El núcleo | 04–08 | Dominas providers, recursos, variables, expresiones y meta-argumentos. |
| 3. Estado y organización | 09–12 | Gestionas el estado, lo guardas en remoto y organizas el código en módulos y entornos. |
| 4. Profesional | 13–16 | Importas, refactorizas, testeas y automatizas con CI/CD. |
| 5. Héroe | 17 | Construyes una plataforma completa que integra todo lo anterior. |

Cada módulo sigue la misma estructura:

1. **Teoría.** Qué es cada pieza, por qué existe y cómo se comporta por dentro. No es una lista de comandos: es el modelo mental que te permitirá resolver problemas que el curso no cubre.
2. **Laboratorio.** Ejercicios guiados en la carpeta `labs/NN-nombre`, que ejecutas en la terminal integrada. Terminan con retos y su solución.
3. **Autoevaluación.** Preguntas con explicación al estilo de la certificación oficial.
4. **Completado.** Marcas el módulo y tu progreso queda guardado en el navegador.

::: tip Cómo sacarle partido
Escribe el código de los laboratorios en lugar de copiarlo cuando puedas. La memoria muscular de escribir `resource "tipo" "nombre" {` cien veces es lo que hace que, más adelante, leas Terraform tan rápido como lees prosa.
:::

## Requisitos

Solo necesitas tres cosas:

- **Docker** con Docker Compose v2: Docker Desktop en Windows o macOS, o Docker Engine en Linux.
- **Conexión a Internet** la primera vez, para construir las imágenes y descargar los providers de Terraform.
- Unos **4 GB de RAM libres** y 3 GB de disco.

No necesitas instalar Terraform en tu equipo, ni tener cuenta en AWS, Azure o Google Cloud. Todo ocurre dentro de contenedores.

## Arrancar el entorno

Desde la carpeta raíz del curso (donde está `docker-compose.yml`):

```console
$ docker compose up -d --build
 ✔ Container curso-terraform-moto-1  Started
 ✔ Container curso-terraform-lab-1   Started
 ✔ Container curso-terraform-web-1   Started
```

La primera vez tarda unos minutos, porque construye la imagen del laboratorio con todas las herramientas. Después arranca en segundos. Cuando termine, abre **http://localhost:8080**.

Para detenerlo todo sin perder tu trabajo:

```console
$ docker compose down
```

Tus laboratorios viven en la carpeta `./labs` de tu equipo, así que sobreviven a cualquier reinicio de los contenedores. Tu progreso del curso se guarda en tu navegador.

::: note Si cambias el contenido del curso
La web se genera al construir la imagen. Si editas los archivos de `content/`, reconstruye solo la web con `docker compose up -d --build web`.
:::

## Qué hay dentro del laboratorio

El entorno lo forman tres contenedores que se comunican entre sí:

```mermaid
flowchart LR
  B[Tu navegador] --> W[web]
  W -->|"/terminal"| L[lab]
  E[Tu editor] -.->|"misma carpeta"| L
  L -->|API de AWS| M[moto]
  L -->|"docker.sock"| D[Docker de tu equipo]
```

- **web**: sirve esta página y hace de puente hacia la terminal.
- **lab**: el contenedor donde trabajas. Tiene Terraform 1.17 y las herramientas que usa un equipo profesional: OpenTofu, TFLint, Trivy, terraform-docs, la CLI de AWS, la CLI de Docker y Graphviz.
- **moto**: un emulador de la API de AWS. Terraform cree que habla con AWS, pero los recursos se crean en memoria, sin coste ni cuenta.

### La terminal integrada

Pulsa el botón **Terminal** de la barra superior o el atajo <kbd>Ctrl</kbd> + <kbd>`</kbd>. Se abre a la derecha, así puedes leer la teoría y escribir comandos a la vez. Si prefieres más espacio, el icono de pestaña nueva la abre a pantalla completa, y puedes arrastrar su borde izquierdo para cambiar el ancho.

La terminal usa una sesión persistente de `tmux`: aunque cambies de página o la abras en varias pestañas, sigues en la misma sesión, con tu historial y tu carpeta actual.

::: tip ¿Prefieres tu propia terminal?
Puedes entrar al mismo contenedor desde la terminal de tu sistema:

```console
$ docker compose exec lab bash -l
```
:::

### Edita con tu editor de siempre

La carpeta `./labs` de tu equipo está montada en `/workspace/labs` dentro del laboratorio. Ábrela con VS Code (o el editor que prefieras), edita allí los `.tf` y ejecuta los comandos en la terminal del curso: los cambios se ven al instante en los dos lados.

Si usas VS Code, instala la extensión oficial **HashiCorp Terraform**: añade resaltado, autocompletado de recursos y argumentos, y formateo al guardar.

### El comando `lab`

Dentro de la terminal tienes un pequeño asistente:

| Comando | Qué hace |
|---|---|
| `lab list` | Lista los laboratorios y marca los que tienen recursos creados. |
| `lab go 04` | Entra en la carpeta del laboratorio 04. |
| `lab check` | Comprueba Docker, el AWS simulado y el acceso al Registry de Terraform. |
| `lab clean 04` | Borra `.terraform`, el estado local y los planes del laboratorio 04. |
| `lab docker-clean` | Elimina contenedores, redes y volúmenes creados por el curso. |
| `lab aws-reset` | Vacía todos los recursos del AWS simulado. |

También hay alias habituales: `tf` (terraform), `tfi` (init), `tfp` (plan), `tfa` (apply) y `tfd` (destroy). En el curso escribiremos siempre el comando completo para que lo memorices.

### El AWS simulado

[Moto](https://github.com/getmoto/moto) es un proyecto open source que reproduce la API de cientos de servicios de AWS. Para los laboratorios es ideal: S3, DynamoDB, IAM, SQS, SNS, VPC o Lambda responden como en AWS, y puedes destruir y crear recursos sin miedo.

El laboratorio ya trae configuradas unas credenciales falsas (`test`/`test`) y la variable `AWS_ENDPOINT_URL=http://moto:5000`, que redirige al emulador tanto la CLI de AWS como el provider de Terraform. En tu navegador puedes ver los recursos creados en el panel de Moto: **http://localhost:5050/moto-api/**.

::: warning Lo que Moto no es
Moto simula la *API*, no la infraestructura: un "servidor EC2" en Moto no arranca ninguna máquina, y un bucket S3 no es accesible desde Internet. Para infraestructura que *funciona* de verdad usaremos el provider de Docker, que crea contenedores reales en tu equipo.
:::

### El socket de Docker

El contenedor `lab` tiene montado `/var/run/docker.sock`, el canal por el que se controla Docker. Gracias a él, el provider de Docker de Terraform puede crear contenedores, redes y volúmenes **en tu Docker**, y verás los servicios que despliegues en `localhost` desde tu navegador.

::: danger Úsalo solo en tu equipo
Quien controla el socket de Docker controla la máquina. Es aceptable en un laboratorio local, pero nunca expongas este entorno a una red ajena ni montes el socket en contenedores de producción sin entender el riesgo. Por eso todos los puertos del curso escuchan solo en `127.0.0.1`.
:::

## Convenciones del curso

Para leer el curso con rapidez conviene conocer sus códigos visuales.

**Bloques de terminal.** Las líneas que empiezan por `$` son comandos que escribes tú; el resto es la salida esperada. El botón *Copiar* copia solo los comandos.

```console
$ terraform version
Terraform v1.17.3
on linux_amd64
```

**Salida de `terraform plan`.** Se colorea como en tu terminal: verde para lo que se crea, ámbar para lo que se modifica y rojo para lo que se destruye.

```plan
  + resource "local_file" "hola" {
      + content  = "¡Hola, Terraform!"
      + filename = "./hola.txt"
    }

  ~ resource "docker_container" "web" {
      ~ restart = "no" -> "unless-stopped"
    }

  - resource "aws_s3_bucket" "viejo" {
      - bucket = "bucket-que-sobra"
    }

Plan: 1 to add, 1 to change, 1 to destroy.
```

**Cajas de aviso.** *Nota* aporta contexto; *Consejo* es una buena práctica; *Atención* señala un error frecuente; *Peligro* avisa de algo que puede destruir datos; *Para la certificación* marca contenido que suele preguntarse en el examen Terraform Associate; *En profundidad* despliega detalles internos opcionales.

::: exam Ejemplo
Las cajas como esta resumen lo que conviene memorizar para el examen oficial de HashiCorp.
:::

## Laboratorio: tu primer apply

::: lab labs/00-bienvenida
Comprueba que el entorno funciona y ejecuta el ciclo completo de Terraform sobre un archivo local.
:::

**1. Comprueba el entorno.** Abre la terminal y ejecuta:

```console
$ lab check
  terraform    Terraform v1.17.3
  docker       conectado (Docker Engine 29.x)
  aws (moto)   conectado (http://moto:5000)
  internet     registry.terraform.io accesible
```

Si alguna línea sale en rojo, revisa la sección de problemas frecuentes al final de este módulo.

**2. Entra en el laboratorio y mira el código.**

```console
$ lab go 00
$ cat main.tf
```

```hcl title="labs/00-bienvenida/main.tf"
terraform {
  required_version = ">= 1.10"

  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

resource "local_file" "hola" {
  filename = "${path.module}/hola.txt"
  content  = "¡Hola, Terraform! Este archivo lo ha creado tu primer apply.\n"
}

output "archivo" {
  value = local_file.hola.filename
}
```

No hace falta que entiendas cada línea todavía: declara que queremos un archivo `hola.txt` con un contenido concreto. En los próximos módulos diseccionaremos cada bloque.

**3. Ejecuta el ciclo de vida completo.**

```console
$ terraform init
Initializing provider plugins...
- Installing hashicorp/local v2.9.1...
Terraform has been successfully initialized!

$ terraform plan
  + resource "local_file" "hola" { ... }
Plan: 1 to add, 0 to change, 0 to destroy.

$ terraform apply
Do you want to perform these actions?
  Enter a value: yes
Apply complete! Resources: 1 added, 0 changed, 0 destroyed.

$ cat hola.txt
¡Hola, Terraform! Este archivo lo ha creado tu primer apply.
```

**4. Comprueba la idempotencia.** Vuelve a ejecutar `terraform apply`. Terraform compara lo que pides con lo que existe y responde *No changes*: no hay nada que hacer. Esta propiedad, llamada **idempotencia**, es la base de todo lo que veremos.

**5. Destruye lo creado.**

```console
$ terraform destroy
Destroy complete! Resources: 1 destroyed.
```

::::: challenge
Cambia el texto de `content`, ejecuta `terraform plan` y fíjate en el símbolo que aparece junto al recurso. ¿Terraform modifica el archivo o lo reemplaza? Lo explicaremos a fondo en el módulo 05.

::: solution
Aparece `-/+` (*must be replaced*): el provider `local` no sabe modificar un archivo existente, así que Terraform lo destruye y lo vuelve a crear. Cada recurso define qué argumentos se pueden cambiar en el sitio y cuáles obligan a reemplazarlo.
:::
:::::

## Problemas frecuentes

| Síntoma | Causa probable | Solución |
|---|---|---|
| `port is already allocated` al arrancar | Otro programa usa el puerto 8080, 7681 o 5050. | Cambia el puerto de la izquierda en `docker-compose.yml`, por ejemplo `"127.0.0.1:8090:80"`. |
| `lab check` no conecta con Docker | El socket no está montado o Docker Desktop no lo expone. | En Docker Desktop, activa *Settings → Advanced → Allow the default Docker socket to be used*. |
| `terraform init` falla al descargar providers | Sin Internet o detrás de un proxy corporativo. | Define `HTTPS_PROXY` en el servicio `lab` del `docker-compose.yml`. |
| La terminal muestra "no responde" | El contenedor `lab` aún arranca o se ha detenido. | `docker compose up -d lab` y recarga la terminal. |

```quiz
? ¿Dónde se guardan los archivos que editas en los laboratorios?
- Dentro del contenedor lab: se pierden al ejecutar docker compose down
+ En la carpeta ./labs de tu equipo, montada como /workspace/labs en el contenedor
- En el AWS simulado
- En el almacenamiento local de tu navegador
> La carpeta ./labs es un volumen montado: tu editor y el contenedor ven los mismos archivos, y sobreviven a cualquier reinicio.

? ¿Qué es Moto?
- Una distribución de Terraform optimizada para contenedores
- Un provider oficial de HashiCorp para pruebas
+ Un emulador de la API de AWS que crea recursos en memoria, sin coste
- Una herramienta de seguridad para analizar código Terraform
> Moto reproduce la API de AWS. Terraform y la CLI de AWS creen hablar con AWS, pero los recursos solo existen en el emulador.

? Ejecutas terraform apply dos veces seguidas sin cambiar el código. ¿Qué ocurre la segunda vez?
- Terraform crea una segunda copia del archivo
- Terraform falla porque el recurso ya existe
+ Terraform no hace nada: detecta que la realidad ya coincide con la configuración
- Terraform destruye el archivo y lo vuelve a crear
> Es la idempotencia: Terraform calcula la diferencia entre lo declarado y lo existente, y si no la hay, no actúa.

? ¿Por qué todos los puertos del curso escuchan solo en 127.0.0.1?
- Porque Docker no permite otra cosa en Windows
+ Porque la terminal y el socket de Docker dan control total sobre tu equipo y no deben ser accesibles desde la red
- Porque Terraform solo funciona en localhost
- Para que la web cargue más rápido
> El laboratorio da acceso a una shell con control del Docker del host. Limitarlo a localhost evita que nadie más en tu red pueda usarlo.
```
