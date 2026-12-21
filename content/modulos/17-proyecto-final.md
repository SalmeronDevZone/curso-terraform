---
title: Proyecto final
short: Proyecto final
stage: heroe
duration: 150
lab: 17-proyecto-final
summary: Construir, desplegar y operar una plataforma web completa con módulos, dos entornos, estado remoto, pruebas y comprobaciones de calidad, aplicando todo lo aprendido en el curso.
objectives:
  - Diseñar una arquitectura modular con responsabilidades claras y composición
  - Desplegar dos entornos independientes con estado remoto y bloqueo
  - Operar la plataforma (escalar, sustituir sin perder datos y detectar fallos)
  - Integrar calidad, seguridad y pruebas en el flujo de trabajo
---

Ha llegado el momento de juntar todas las piezas. En este proyecto vas a desplegar una **plataforma web completa**: un balanceador que reparte el tráfico entre varias réplicas de una aplicación, una base de datos PostgreSQL con almacenamiento persistente en una red aislada y tres servicios gestionados de AWS. Todo en dos entornos, con estado remoto, pruebas y comprobaciones de calidad.

No vas a escribir el proyecto desde cero: el código completo está en el laboratorio. Lo que importa ahora es **leerlo como lo leería una revisora experta**, entender cada decisión y operarlo como harías con una plataforma real.

## La arquitectura

```mermaid
flowchart TB
  U["Navegador"] -->|":8110 dev / :8115 prod"| LB["nginx<br/>balanceador"]
  subgraph FE["red frontend"]
    LB
    A0["app-0"]
    A1["app-1"]
  end
  subgraph BE["red backend (interna)"]
    DB[("PostgreSQL<br/>+ volumen")]
  end
  LB --> A0
  LB --> A1
  A0 --> DB
  A1 --> DB
  A0 -.-> AWS["S3 · DynamoDB · SQS<br/>(Moto)"]
  A1 -.-> AWS
```

| Componente | Implementación | Por qué así |
|---|---|---|
| Balanceador | nginx con configuración generada por `templatefile` | La lista de réplicas sale del propio Terraform: escalar actualiza el balanceador solo |
| Aplicación | N contenedores `traefik/whoami` | Responde con su nombre, así se ve qué réplica atiende cada petición |
| Base de datos | PostgreSQL 17 con volumen y *healthcheck* | Los datos sobreviven a la sustitución del contenedor |
| Redes | `frontend` y `backend` (interna) | La base de datos no es accesible ni desde el host ni desde el balanceador |
| Servicios de AWS | S3, DynamoDB, SQS con cola de fallidos | Servicios gestionados reales del proveedor de AWS, contra Moto |
| Estado | Backend S3 con bloqueo, una clave por entorno | Entornos aislados y estado compartible |

## Qué módulo del curso hay detrás de cada pieza

| Requisito | Dónde lo aprendiste |
|---|---|
| Módulos pequeños y su composición | 11 · Módulos |
| `dev` y `prod` en directorios separados | 12 · Entornos |
| Estado remoto con bootstrap y configuración parcial | 10 · Backends |
| `count`, `dynamic`, `for` | 7 y 8 · Expresiones y meta-argumentos |
| Validaciones de variables | 6 · Variables |
| `templatefile` para nginx y para el SQL inicial | 7 · Expresiones |
| `ignore_changes` | 8 · Meta-argumentos |
| Bloque `check`, `terraform test`, TFLint y Trivy | 15 · Calidad |
| `-replace`, lectura de planes | 13 · Refactorizar y 16 · Equipo |

## La estructura del proyecto

```tree
labs/17-proyecto-final/
├── Makefile                  # la interfaz del equipo: make plan, make apply…
├── bootstrap/                # bucket del estado (estado local)
├── entornos/
│   ├── backend.hcl           # configuración parcial común
│   ├── dev/                  # 2 réplicas, puerto 8110
│   │   ├── main.tf           # backend, proveedores y module "plataforma"
│   │   └── terraform.tfvars
│   └── prod/                 # 3 réplicas, puerto 8115
├── modulos/
│   ├── plataforma/           # composición: une los demás módulos
│   ├── red/
│   ├── base-datos/
│   ├── app/
│   ├── balanceador/          # con plantilla y pruebas
│   └── almacenamiento/
├── scripts/limpiar.sh
└── solucion/cache/           # solución del reto
```

Hay tres niveles con responsabilidades distintas:

1. **Módulos de componente** (`red`, `base-datos`, `app`, `balanceador`, `almacenamiento`): cada uno hace una cosa, recibe lo que necesita por variables y expone lo que otros necesitan por outputs. Ninguno configura proveedores.
2. **Módulo de composición** (`plataforma`): conecta los componentes. Aquí se decide que la app va en las dos redes o que recibe la URL de la base de datos.
3. **Entornos** (`dev`, `prod`): solo backend, proveedores y valores. Añadir `staging` es copiar una carpeta y cambiar tres números.

## Recorrido por el código

### La composición

```hcl title="modulos/plataforma/main.tf (fragmento)"
module "base_datos" {
  source = "../base-datos"

  prefijo = local.prefijo
  entorno = var.entorno
  red     = module.red.backend
}

module "app" {
  source = "../app"

  prefijo  = local.prefijo
  replicas = var.replicas
  redes    = [module.red.frontend, module.red.backend]

  configuracion = {
    ENTORNO       = var.entorno
    DATABASE_URL  = module.base_datos.url
    S3_BUCKET     = module.almacenamiento.bucket
    SQS_QUEUE_URL = module.almacenamiento.cola_eventos
  }
}

module "balanceador" {
  source = "../balanceador"

  prefijo    = local.prefijo
  red        = module.red.frontend
  puerto     = var.puerto
  servidores = module.app.nombres
}
```

No hay ni un `depends_on`: el orden sale solo de las referencias. Terraform sabe que la red va antes que la base de datos, la base de datos antes que la app (necesita su URL) y la app antes que el balanceador (necesita los nombres de las réplicas).

### La base de datos

```hcl title="modulos/base-datos/main.tf (fragmento)"
resource "docker_container" "bd" {
  # ...
  volumes {
    volume_name    = docker_volume.datos.name
    container_path = "/var/lib/postgresql/data"
  }

  upload {
    file    = "/docker-entrypoint-initdb.d/01-esquema.sql"
    content = templatefile("${path.module}/esquema.sql.tftpl", { entorno = var.entorno })
  }

  healthcheck {
    test     = ["CMD-SHELL", "pg_isready -U ${var.usuario} -d ${var.nombre_bd}"]
    interval = "2s"
    retries  = 20
  }

  wait = true
}
```

- El **volumen** es un recurso aparte: si el contenedor se sustituye, el volumen sigue ahí con los datos.
- El **esquema inicial** se genera con `templatefile` y PostgreSQL lo ejecuta la primera vez que arranca. Es declarativo, sin provisioners.
- Con **`wait = true`**, Terraform no da el contenedor por creado hasta que el *healthcheck* pasa. Así la app no arranca contra una base de datos que aún no acepta conexiones.

La contraseña la genera `random_password` y queda en el estado como valor sensible. Es una concesión consciente: el estado vive en un backend cifrado con acceso restringido. En una nube real, lo ideal sería que el servicio gestionara la credencial (como `manage_master_user_password` en RDS) o usar argumentos write-only.

### El balanceador

```text title="modulos/balanceador/plantillas/nginx.conf.tftpl"
upstream app {
    # Memoria compartida: todos los workers de nginx siguen el mismo turno rotatorio.
    zone app 64k;

%{ for servidor in servidores ~}
    server ${servidor}:80;
%{ endfor ~}
}
```

Cuando cambia el número de réplicas, cambia la plantilla renderizada, y con ella el archivo subido al contenedor: Terraform sustituye el balanceador con la nueva lista.

::: note Una historia real de este proyecto
La primera versión de esta plantilla no tenía la línea `zone`. El despliegue funcionaba, las pruebas pasaban… y todas las peticiones llegaban a `app-0`. El motivo: nginx usa varios procesos *worker*, cada uno con su propio turno rotatorio, y cada conexión nueva caía en un worker que empezaba por el primer servidor. `zone` pone el turno en memoria compartida. La moraleja: Terraform garantiza que la infraestructura es la que has declarado, pero no que la hayas declarado bien. Por eso existen los checks y las pruebas de humo, como `make probar`.
:::

### El almacenamiento

```hcl title="modulos/almacenamiento/main.tf (fragmento)"
resource "aws_sqs_queue" "eventos" {
  name                    = "${var.prefijo}-eventos"
  sqs_managed_sse_enabled = true

  lifecycle {
    ignore_changes = [redrive_policy]
  }
}

resource "aws_sqs_queue_redrive_policy" "eventos" {
  queue_url = aws_sqs_queue.eventos.id

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.fallidos.arn
    maxReceiveCount     = 5
  })
}
```

La política de reenvío a la cola de fallidos se gestiona con un recurso aparte. La cola ignora ese atributo para que **dos recursos no gestionen lo mismo**, el mismo patrón que se usa con las reglas de un grupo de seguridad declaradas por separado. El bucket repite lo aprendido en el módulo 15: cifrado, bloqueo de acceso público y excepciones de Trivy documentadas en el código.

### La comprobación de salud

```hcl title="modulos/plataforma/main.tf (fragmento)"
check "plataforma_responde" {
  data "http" "salud" {
    url = "http://host.docker.internal:${var.puerto}/salud"
  }

  assert {
    condition     = data.http.salud.status_code == 200
    error_message = "El balanceador de ${var.entorno} no responde en el puerto ${var.puerto}."
  }
}
```

En el primer plan avisará (aún no hay nada desplegado). A partir de ahí, cada plan confirma que la plataforma responde.

### El Makefile

Un `Makefile` da al equipo una interfaz común: nadie tiene que recordar `-chdir`, `-backend-config` ni las opciones del CI. `make plan ENV=prod` hace lo mismo en el portátil de cualquiera y en el pipeline.

::: exam
Este módulo no tiene preguntas nuevas de examen, pero repasa con él los temas más preguntados: orden implícito por referencias, `count` y `for_each`, módulos y sus outputs, backends con configuración parcial, `sensitive` y el estado, y la lectura de planes con sustituciones.
:::

## Laboratorio: despliega y opera la plataforma

::: lab labs/17-proyecto-final
Vas a desplegar dos entornos completos, comprobar el reparto de carga, escalar, sustituir la base de datos sin perder datos, pasar las comprobaciones de calidad y, como reto, añadir una caché.
:::

**1. Prepara el estado remoto.**

```console
$ lab go 17
$ make
$ make bootstrap
```

`make` sin argumentos muestra los objetivos disponibles. `bootstrap` crea el bucket `curso-17-tfstate` con estado local, como en el módulo 10.

**2. Despliega dev.**

```console
$ make init
$ make plan
Plan: 18 to add, 0 to change, 0 to destroy.
Warning: Error making request
  with module.plataforma.data.http.salud
$ make apply
```

Lee el plan antes de aplicar: localiza los cinco módulos y los recursos de cada uno. El aviso del check es esperable, porque aún no existe el balanceador. Las colas SQS tardan unos segundos en crearse en Moto.

**3. Comprueba que funciona.**

```console
$ make output
$ make probar
Name: curso-17-dev-app-0
Name: curso-17-dev-app-1
Name: curso-17-dev-app-0
...
```

Abre http://localhost:8110 en el navegador y recarga varias veces: cambia el nombre de la réplica y la IP. Ahora entra en la base de datos:

```console
$ make psql
plataforma=# SELECT * FROM configuracion;
plataforma=# \q
```

La base de datos no tiene ningún puerto publicado: solo es accesible desde la red interna. Para ver cómo recibe la app su configuración:

```console
$ docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' curso-17-dev-app-0
```

**4. Despliega prod.**

```console
$ make init plan apply ENV=prod
$ make probar ENV=prod
$ aws s3 ls s3://curso-17-tfstate --recursive
dev/plataforma.tfstate
prod/plataforma.tfstate
```

Dos entornos con el mismo código, distintos valores y estados separados. Prod tiene tres réplicas en el puerto 8115.

**5. Escala.** En `entornos/prod/terraform.tfvars`, cambia `replicas = 3` por `4`:

```console
$ make plan ENV=prod
  # module.plataforma.module.app.docker_container.app[3] will be created
  # module.plataforma.module.balanceador.docker_container.lb must be replaced
Plan: 2 to add, 0 to change, 1 to destroy.
$ make apply ENV=prod && make probar ENV=prod
```

El balanceador se sustituye porque cambia su configuración. En producción eso supone un corte de unos segundos. ¿Cómo lo evitarías? Piénsalo antes de seguir (hay ideas en la sección final).

**6. Sustituye la base de datos sin perder datos.**

```console
$ docker exec curso-17-prod-db psql -U app -d plataforma -c "INSERT INTO visitas (replica) VALUES ('prueba')"
$ terraform -chdir=entornos/prod apply -replace=module.plataforma.module.base_datos.docker_container.bd
$ docker exec curso-17-prod-db psql -U app -d plataforma -c "SELECT * FROM visitas"
```

El contenedor es nuevo, pero la fila sigue ahí: vive en el volumen, que Terraform no ha tocado.

**7. Calidad y pruebas.**

```console
$ make calidad
$ make test
Success! 4 passed, 0 failed.
```

`calidad` ejecuta `fmt`, `validate`, TFLint en todos los módulos y Trivy sobre `modulos/`. Las pruebas del balanceador usan un proveedor de Docker simulado, así que no crean nada.

**8. Provoca un fallo.**

```console
$ docker stop curso-17-dev-lb
$ make plan
Warning: Error making request
  with module.plataforma.data.http.salud, in check "plataforma_responde"
$ docker start curso-17-dev-lb
```

**9. Limpia todo.**

```console
$ make limpiar
```

Destruye prod, dev, vacía todas las versiones del bucket del estado y destruye el bootstrap, en ese orden.

:::: challenge
Añade a la plataforma una **caché Redis** (`redis:8-alpine`) en la red interna, accesible para la app con el alias `cache`, y pasa a la aplicación la variable `REDIS_URL=redis://cache:6379`. Crea un módulo `modulos/cache` y llámalo desde `plataforma`. Comprueba que funciona con `docker exec curso-17-dev-cache redis-cli ping`.

::: solution
El módulo completo está en `solucion/cache/main.tf`: una imagen, un contenedor con el alias `cache` en la red interna, un *healthcheck* con `redis-cli ping`, `wait = true` y un output `url`. En `modulos/plataforma/main.tf`:

```hcl
module "cache" {
  source = "../cache"

  prefijo = local.prefijo
  red     = module.red.backend
}
```

Y en el mapa `configuracion` del módulo `app`:

```hcl
    REDIS_URL = module.cache.url
```

```console
$ cp -r solucion/cache modulos/cache      # si no lo has escrito tú
$ make init && make plan
  # module.plataforma.module.cache.docker_container.cache will be created
  # module.plataforma.module.app.docker_container.app[0] must be replaced
Plan: 4 to add, 0 to change, 2 to destroy.
$ make apply
$ docker exec curso-17-dev-cache redis-cli ping
PONG
```

Las réplicas se sustituyen porque cambian sus variables de entorno. Es otro buen ejemplo de por qué hay que leer el plan: un cambio aparentemente aditivo también reinicia la aplicación. `make init` hace falta porque has añadido un módulo nuevo.
:::
::::

## Más allá del curso

El proyecto está listo para crecer. Algunas ideas, de menor a mayor esfuerzo:

- **Sin cortes al escalar.** En lugar de sustituir el balanceador, monta su configuración desde un archivo local (`local_file`) y recárgala con `nginx -s reload` desde una acción o un `terraform_data`. O usa un balanceador gestionado, que actualiza sus destinos sin reiniciar (en AWS, un ALB con `aws_lb_target_group_attachment`).
- **Un entorno `staging`**: copia `entornos/dev`, cambia el puerto y la clave del backend.
- **El pipeline del módulo 16** sobre este proyecto: `make calidad test plan` en cada PR y `make apply` tras aprobar.
- **Políticas propias**: prohibir más de 5 réplicas en dev o exigir que prod tenga al menos 2.
- **Pruebas de integración** de `plataforma` con `terraform test` y `command = apply`, comprobando con un `check` que el balanceador responde.
- **A la nube de verdad.** Cambia los componentes de Docker por sus equivalentes gestionados (ECS o EKS para la app, RDS para la base de datos, un ALB como balanceador), elimina los ajustes de Moto de los proveedores y del backend, y usa credenciales temporales. La estructura del proyecto (componentes, composición, entornos) no cambia.

## Y ahora qué

Has recorrido Terraform de punta a punta: desde el primer `init` hasta una plataforma modular con varios entornos, estado remoto, pruebas, seguridad y un flujo de trabajo de equipo. Para seguir creciendo:

1. **Practica con una nube real**: los niveles gratuitos de AWS, Azure y Google Cloud bastan para repetir los laboratorios sin emulador.
2. **Certifícate**: el anexo de certificación repasa los objetivos del examen *Terraform Associate* y cómo prepararlo con este curso.
3. **Explora otros proveedores**: Kubernetes, Helm, GitHub, Cloudflare, Datadog… Todo lo que tenga una API puede gestionarse con Terraform.
4. **Prueba OpenTofu**: la terminal del curso incluye `tofu`. Casi todo lo aprendido funciona igual, y conocer las diferencias te hará más versátil.
5. **Contribuye**: publica un módulo, mejora la documentación de un proveedor o responde dudas en la comunidad. Explicar algo es la mejor forma de dominarlo.

```quiz
? En el proyecto, ¿por qué la base de datos solo está conectada a la red backend, marcada como internal?
- Porque Docker no permite publicar puertos de PostgreSQL
+ Para que no sea accesible desde el host ni desde el balanceador: solo las réplicas de la app pueden llegar a ella
- Para que Terraform la cree antes que la app
- Porque las redes internas son más rápidas
> Es el principio de mínimo privilegio aplicado a la red: cada componente solo ve lo que necesita.

? ¿Cómo sabe Terraform que debe crear la app antes que el balanceador si no hay ningún depends_on?
- Por el orden de los bloques module en el archivo
- Porque los módulos se crean en orden alfabético
+ Porque el balanceador recibe module.app.nombres: la referencia crea la dependencia implícita
- No lo sabe: los crea en paralelo y el balanceador reintenta
> Las referencias entre módulos construyen el grafo, igual que entre recursos.

? Ejecutas terraform apply -replace sobre el contenedor de PostgreSQL. ¿Por qué no se pierden los datos?
- Porque Terraform hace una copia de seguridad antes de sustituir
+ Porque los datos viven en un docker_volume, un recurso aparte que no se sustituye
- Porque PostgreSQL guarda los datos en el estado de Terraform
- Porque -replace no destruye el contenedor
> Separar los datos (volumen) del cómputo (contenedor) permite sustituir uno sin perder el otro.

? Añades una variable de entorno a la app y el plan muestra las réplicas con "must be replaced". ¿Por qué?
+ En docker_container, cambiar env obliga a recrear el contenedor
- Porque has cambiado el número de réplicas
- Porque falta un bloque moved
- Porque el estado está bloqueado
> Muchos atributos no se pueden cambiar en un recurso existente. Leer el plan te avisa de que un cambio aditivo también reinicia la aplicación.

? ¿Qué aporta el módulo plataforma frente a llamar a los cinco módulos directamente desde cada entorno?
- Nada, es solo una capa más
- Permite usar otro proveedor
+ La composición se escribe una vez: los entornos solo aportan valores, y no pueden divergir en estructura
- Hace que el estado sea más pequeño
> Si cada entorno compusiera los módulos por su cuenta, dev y prod acabarían siendo distintos con el tiempo.

? La aws_sqs_queue tiene ignore_changes = [redrive_policy]. ¿Cuál es el motivo?
- Ocultar un error del proveedor
+ La política la gestiona el recurso aws_sqs_queue_redrive_policy, y dos recursos no deben gestionar el mismo atributo
- Evitar que la cola se destruya
- Hacer que la cola sea más rápida
> Es el mismo patrón que con las reglas de un grupo de seguridad declaradas como recursos separados.
```
