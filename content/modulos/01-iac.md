---
title: Infraestructura como código
short: Infraestructura como código
stage: fundamentos
duration: 45
summary: El problema que resuelve la infraestructura como código, los modelos declarativo e imperativo, y cómo está construido Terraform por dentro.
objectives:
  - Explicar qué es la infraestructura como código y qué problemas resuelve
  - Distinguir entre enfoques declarativos e imperativos, y entre infraestructura mutable e inmutable
  - Situar Terraform frente a Ansible, CloudFormation, Pulumi u OpenTofu
  - Describir la arquitectura de Terraform y su flujo de trabajo
---

Antes de escribir código conviene entender *por qué* existe Terraform. Este módulo es teórico, pero no lo saltes: los conceptos de **estado deseado**, **idempotencia** y **deriva** aparecen en todos los módulos siguientes y en todas las preguntas difíciles de la certificación.

## El problema: infraestructura hecha a mano

Imagina un equipo que gestiona su infraestructura desde la consola web de su proveedor de nube. Para lanzar un entorno nuevo, alguien hace clic en decenas de pantallas: crea una red, sus subredes, unas reglas de firewall, una base de datos, varios servidores, un balanceador… Esta forma de trabajar tiene nombre propio: *ClickOps*. Funciona para un prototipo, pero en cuanto el sistema crece aparecen problemas muy concretos:

- **No es reproducible.** Crear un segundo entorno idéntico (pruebas, otra región, recuperación ante desastres) depende de que alguien repita cientos de clics sin equivocarse.
- **No hay historial.** ¿Quién abrió el puerto 22 al mundo, cuándo y por qué? La consola no guarda ese contexto, o lo guarda en un registro de auditoría que nadie lee.
- **Los entornos divergen.** Producción recibe un parche urgente que nunca llega a pruebas. Meses después, algo que funciona en pruebas falla en producción. A esta divergencia se le llama **deriva de configuración** (*configuration drift*).
- **Servidores copo de nieve.** Cada máquina acumula ajustes manuales hasta volverse única e irreemplazable. Nadie se atreve a tocarla.
- **El conocimiento vive en personas.** Si quien montó la infraestructura se va, se lleva el mapa.
- **Es lento y no escala.** Cada cambio exige una persona disponible, y los errores humanos crecen con el número de recursos.

Los scripts (Bash, PowerShell) mejoran la reproducibilidad, pero introducen problemas nuevos: un script que crea una red falla la segunda vez porque la red ya existe, y otro que la borra no sabe qué depende de ella.

## Qué es la infraestructura como código

La **infraestructura como código** (*Infrastructure as Code*, IaC) consiste en describir la infraestructura en archivos de texto que se tratan exactamente igual que el código de una aplicación: se versionan en Git, se revisan en *pull requests*, se prueban y se despliegan con pipelines automáticos.

Esto trae beneficios inmediatos:

| Beneficio | Qué significa en la práctica |
|---|---|
| Reproducibilidad | El mismo código crea entornos idénticos en minutos, tantas veces como haga falta. |
| Trazabilidad | Git registra quién cambió qué, cuándo y por qué (el mensaje del commit). |
| Revisión | Los cambios de infraestructura pasan por *code review* antes de aplicarse. |
| Documentación viva | El código *es* la documentación, y nunca se queda desactualizado. |
| Automatización | Los pipelines aplican cambios sin intervención manual y de forma consistente. |
| Recuperación | Ante un desastre, la infraestructura se reconstruye desde el repositorio. |
| Reutilización | Los patrones se empaquetan en módulos que comparten varios equipos. |

## Declarativo frente a imperativo

Hay dos formas de decirle a una máquina lo que quieres.

El enfoque **imperativo** describe *los pasos*: "crea una red; después crea una subred dentro; si la red ya existe, salta este paso". El enfoque **declarativo** describe *el resultado*: "quiero que exista una red con esta subred". El sistema calcula los pasos necesarios para llegar ahí desde donde esté.

Compara un script imperativo con su equivalente declarativo en Terraform:

```bash title="imperativo.sh"
# Hay que prever cada caso: ¿existe ya?, ¿tiene la configuración correcta?
if ! aws s3api head-bucket --bucket datos-app 2>/dev/null; then
  aws s3api create-bucket --bucket datos-app
fi
aws s3api put-bucket-versioning --bucket datos-app \
  --versioning-configuration Status=Enabled
```

```hcl title="declarativo.tf"
# Solo se describe el estado deseado. Terraform decide qué hacer.
resource "aws_s3_bucket" "datos" {
  bucket = "datos-app"
}

resource "aws_s3_bucket_versioning" "datos" {
  bucket = aws_s3_bucket.datos.id
  versioning_configuration {
    status = "Enabled"
  }
}
```

El script funciona, pero cada nueva propiedad añade más ramas `if`. Y borrar el bucket exige escribir *otro* script. En la versión declarativa, para borrarlo basta con eliminar el bloque: Terraform detecta que el recurso sobra y lo destruye.

| | Imperativo | Declarativo |
|---|---|---|
| Describes | Los pasos (el *cómo*) | El resultado (el *qué*) |
| Estado actual | Lo tienes que comprobar tú | Lo calcula la herramienta |
| Repetir la ejecución | Puede fallar o duplicar recursos | Converge al mismo resultado |
| Eliminar recursos | Escribes la lógica de borrado | Borras la declaración |
| Ejemplos | Bash, SDKs, CLI de la nube | Terraform, CloudFormation, Kubernetes |

### Idempotencia y convergencia

Una operación es **idempotente** si ejecutarla una o cien veces produce el mismo resultado. `terraform apply` lo es: si la infraestructura ya coincide con el código, no hace nada.

Terraform trabaja comparando tres cosas: **el estado deseado** (tu código), **el estado conocido** (lo que Terraform recuerda haber creado, guardado en el archivo de *state*) y **el estado real** (lo que existe de verdad en el proveedor). A partir de las diferencias calcula un plan que hace **converger** la realidad hacia el código.

```mermaid
flowchart LR
  C["Estado deseado<br/>tu código .tf"] --> P{"terraform plan<br/>compara"}
  S["Estado conocido<br/>terraform.tfstate"] --> P
  R["Estado real<br/>APIs del proveedor"] --> P
  P --> A["Plan de acciones<br/>crear · cambiar · destruir"]
  A --> X["terraform apply"]
  X --> R
  X --> S
```

## Mutable frente a inmutable

Otra distinción importante es qué haces cuando algo tiene que cambiar.

- **Infraestructura mutable**: actualizas los servidores existentes en el sitio (instalas un paquete, cambias un archivo de configuración). Es lo que hacen herramientas como Ansible o Puppet. Con el tiempo, cada servidor acumula su propia historia.
- **Infraestructura inmutable**: nunca modificas un servidor en marcha. Construyes una imagen nueva (por ejemplo con Packer o como imagen de contenedor), despliegas instancias nuevas y retiras las antiguas. Cada versión es conocida y reproducible.

Terraform encaja de forma natural con el modelo inmutable: muchos cambios en un recurso implican **reemplazarlo** (destruir y crear), y verás ese comportamiento en el plan con el símbolo `-/+`.

## El panorama de herramientas

"Infraestructura como código" agrupa herramientas con propósitos distintos. Confundirlas es un error frecuente:

| Categoría | Para qué sirve | Herramientas |
|---|---|---|
| Aprovisionamiento | Crear y gestionar recursos: redes, máquinas, bases de datos, DNS, cuentas… | **Terraform**, OpenTofu, CloudFormation, Bicep, Pulumi |
| Gestión de configuración | Configurar el software *dentro* de servidores que ya existen. | Ansible, Chef, Puppet, Salt |
| Construcción de imágenes | Crear imágenes de máquina o de contenedor ya configuradas. | Packer, Dockerfile |
| Orquestación | Desplegar y operar aplicaciones sobre una plataforma. | Kubernetes, Helm, Nomad |

Dentro del aprovisionamiento, las diferencias principales son estas:

| Herramienta | Lenguaje | Alcance | Estado |
|---|---|---|---|
| Terraform | HCL | Cualquier API con provider: miles | Archivo de estado gestionado por ti o por HCP Terraform |
| OpenTofu | HCL | Igual que Terraform (fork compatible) | Igual que Terraform, con cifrado de estado nativo |
| CloudFormation | YAML / JSON | Solo AWS | Gestionado por AWS |
| Bicep / ARM | Bicep / JSON | Solo Azure | Gestionado por Azure |
| Pulumi | TypeScript, Python, Go… | Multiproveedor | Servicio de Pulumi o backend propio |

::: tip Terraform y Ansible no compiten
Se complementan: Terraform crea la máquina virtual y su red; Ansible (o mejor aún, una imagen inmutable) configura lo que corre dentro. Usar Terraform para configurar paquetes dentro de un servidor suele acabar mal, como verás en el módulo 14.
:::

## Por qué Terraform

Terraform se convirtió en el estándar de facto del aprovisionamiento por varias razones:

- **Un único flujo para todo.** El mismo lenguaje y el mismo `plan`/`apply` sirven para AWS, Azure, Google Cloud, Kubernetes, GitHub, Cloudflare, Datadog o un contenedor Docker en tu portátil. Hay **miles de providers** en el [Terraform Registry](https://registry.terraform.io).
- **El plan antes de actuar.** Ves exactamente qué va a crear, cambiar o destruir antes de que ocurra. Esto convierte los cambios de infraestructura en algo revisable.
- **Un grafo de dependencias.** Terraform deduce el orden correcto de creación y paraleliza lo que es independiente.
- **Módulos.** Los patrones se empaquetan y se reutilizan, igual que las librerías en programación.
- **Ecosistema y comunidad.** Documentación abundante, módulos públicos, herramientas de terceros y una certificación oficial.

## Cómo funciona Terraform por dentro

Terraform es un único binario escrito en Go que no sabe nada de AWS, de Docker ni de ninguna plataforma. Toda esa lógica vive en los **providers**, programas independientes que Terraform descarga y con los que se comunica mediante un protocolo RPC.

```mermaid
flowchart TB
  subgraph TU["Tu proyecto"]
    TF[".tf<br/>configuración"]
    ST["terraform.tfstate<br/>estado"]
  end
  subgraph CORE["Terraform Core"]
    G["Lee la configuración y el estado<br/>construye el grafo de dependencias<br/>calcula el plan y lo ejecuta"]
  end
  subgraph PROV["Providers (plugins)"]
    P1["hashicorp/aws"]
    P2["kreuzwerker/docker"]
    P3["hashicorp/random"]
  end
  TF --> G
  ST <--> G
  G <-->|gRPC| P1
  G <-->|gRPC| P2
  G <-->|gRPC| P3
  P1 <-->|HTTPS| API1["API de AWS"]
  P2 <-->|socket| API2["Docker Engine"]
```

**Terraform Core** se encarga de lo común a cualquier plataforma: interpretar el lenguaje, construir el grafo de dependencias, calcular las diferencias, ordenar las operaciones y gestionar el estado.

**Cada provider** conoce una API: qué tipos de recursos existen (`aws_s3_bucket`, `docker_container`…), qué argumentos aceptan y cómo crear, leer, actualizar y borrar cada uno. Los providers se versionan y publican de forma independiente.

El **estado** es la memoria de Terraform: un archivo JSON que asocia cada recurso de tu código con el objeto real que representa (por ejemplo, `aws_s3_bucket.datos` ↔ el bucket `datos-app`). Le dedicamos los módulos 09 y 10.

## El flujo de trabajo

El trabajo diario con Terraform sigue siempre el mismo ciclo:

```mermaid
flowchart LR
  W["Escribir<br/>.tf"] --> I["init<br/>prepara el directorio"]
  I --> P["plan<br/>previsualiza"]
  P --> A["apply<br/>ejecuta"]
  A --> W
  A -.-> D["destroy<br/>elimina todo"]
```

1. **Write**: escribes o modificas la configuración.
2. **Init**: `terraform init` prepara el directorio: descarga providers y módulos y configura dónde se guarda el estado.
3. **Plan**: `terraform plan` compara código, estado y realidad, y muestra qué cambiaría.
4. **Apply**: `terraform apply` ejecuta el plan tras tu confirmación y actualiza el estado.
5. **Destroy**: `terraform destroy` elimina todo lo gestionado por la configuración. Se usa en entornos efímeros, no en el día a día de producción.

## Terraform, OpenTofu y HCP Terraform

Conviene conocer el contexto del ecosistema, porque aparece a menudo en conversaciones técnicas:

- **Terraform** lo creó HashiCorp en 2014. En agosto de 2023 cambió su licencia de MPL 2.0 (open source) a **BUSL 1.1**, que restringe usarlo para construir productos que compitan con HashiCorp. Para uso interno en empresas y para aprender, no cambia nada. IBM completó la compra de HashiCorp en 2025.
- **OpenTofu** es un *fork* de la última versión open source de Terraform, mantenido bajo la Linux Foundation con licencia MPL 2.0. Su lenguaje y su CLI (`tofu`) son prácticamente compatibles; ha añadido funciones propias como el cifrado del estado. El laboratorio incluye `tofu` para que puedas compararlos.
- **HCP Terraform** (antes *Terraform Cloud*) es el servicio gestionado de HashiCorp: guarda el estado, ejecuta planes y aplicaciones en remoto, y añade políticas, permisos y registro privado de módulos. **Terraform Enterprise** es su versión autoalojada.

::: note ¿Terraform u OpenTofu?
Todo lo que aprendas en este curso se aplica a ambos. Las diferencias aparecen en funciones recientes de cada proyecto, que señalaremos cuando sean relevantes.
:::

## Lo que Terraform no hace bien

Ninguna herramienta es universal. Terraform no es la mejor opción para:

- **Configurar software dentro de servidores**: para eso existen las imágenes inmutables y la gestión de configuración.
- **Desplegar aplicaciones a diario**: suele ser trabajo de un pipeline de CI/CD o de Kubernetes. Terraform crea la plataforma; la aplicación se despliega encima.
- **Orquestar procesos con pasos condicionales complejos**: es declarativo, no un lenguaje de *workflows*.
- **Operaciones sin estado deseado claro**, como migrar los datos de una base de datos.

::: exam
Memoriza los beneficios de la IaC (versionado, reproducibilidad, automatización, colaboración) y que Terraform es **declarativo**, **multiproveedor** y basado en **providers**. Las preguntas suelen plantear escenarios: "¿qué herramienta o enfoque resuelve X?".
:::

```quiz
? Un servidor de producción tiene un ajuste manual que no existe en el código ni en el entorno de pruebas. ¿Cómo se llama este problema?
- Idempotencia
+ Deriva de configuración (configuration drift)
- Infraestructura inmutable
- Convergencia
> La deriva es la diferencia entre lo que describe el código (o lo esperado) y lo que existe realmente, normalmente por cambios manuales.

? ¿Qué caracteriza a una herramienta declarativa como Terraform?
- Ejecuta los pasos en el orden exacto en que se escriben
+ Describes el resultado final y la herramienta calcula las acciones para llegar a él
- Solo funciona con un proveedor de nube
- Requiere comprobar manualmente si cada recurso existe
> En el modelo declarativo describes el estado deseado; Terraform compara con el estado actual y decide qué crear, cambiar o destruir.

? ¿Qué componente de Terraform sabe cómo crear un bucket de S3?
- Terraform Core
- El archivo de estado
+ El provider de AWS
- El Terraform Registry
> Terraform Core es agnóstico de la plataforma. Los providers implementan la lógica de cada API: tipos de recursos, argumentos y operaciones CRUD.

? Quieres instalar y configurar nginx dentro de 200 servidores que ya existen. ¿Qué tipo de herramienta encaja mejor?
- Una herramienta de aprovisionamiento como Terraform
+ Una herramienta de gestión de configuración como Ansible (o, mejor, imágenes inmutables)
- CloudFormation
- Un provider de Docker
> Terraform aprovisiona recursos. Configurar software dentro de servidores existentes es terreno de la gestión de configuración o de imágenes preconstruidas.

? ¿Qué es OpenTofu?
- La versión de pago de Terraform
- El nuevo nombre de Terraform Cloud
+ Un fork open source de Terraform mantenido bajo la Linux Foundation
- Un provider para gestionar Kubernetes
> OpenTofu nació en 2023 a partir de la última versión de Terraform con licencia MPL, tras el cambio de licencia a BUSL.
```
