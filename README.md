<div align="center">

# Terraform · de cero a héroe

**Curso práctico y completo de Terraform en español.**<br>
Teoría explicada a fondo, laboratorios que se ejecutan de verdad y una terminal integrada en la web.<br>
Todo en Docker: sin cuenta en la nube, sin tarjeta de crédito, sin instalar nada más.

[![Terraform 1.17](https://img.shields.io/badge/Terraform-1.17-7B42BC?logo=terraform&logoColor=white)](https://developer.hashicorp.com/terraform)
[![OpenTofu 1.13](https://img.shields.io/badge/OpenTofu-1.13-FFDA18?logo=opentofu&logoColor=black)](https://opentofu.org)
[![Docker Compose](https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white)](https://docs.docker.com/compose/)
[![AWS simulado con Moto](https://img.shields.io/badge/AWS-simulado_con_Moto-FF9900)](https://github.com/getmoto/moto)
[![Idioma: español](https://img.shields.io/badge/idioma-español-C60B1E)](#temario)

[Empezar](#empezar-en-un-minuto) · [Capturas](#así-se-ve) · [Temario](#temario) · [Cómo funciona](#cómo-funciona) · [Problemas frecuentes](#solución-de-problemas)

<br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/capturas/portada.png">
  <img src="docs/capturas/portada-clara.png" alt="Portada del curso: «De tu primer init a infraestructura de producción», junto a un plan de Terraform con los 18 módulos del curso" width="100%">
</picture>

</div>

## Por qué este curso

- **Teoría que explica el porqué.** No es una lista de comandos: cada módulo cuenta cómo construye Terraform el grafo de dependencias, qué guarda en el estado, cuándo un cambio reemplaza un recurso y qué hacer cuando algo sale mal. Con diagramas y salidas reales de `plan` comentadas.
- **Laboratorios que funcionan.** 17 laboratorios probados de principio a fin que crean contenedores Docker y recursos en un AWS simulado ([Moto](https://github.com/getmoto/moto)). Puedes romper lo que quieras: nada cuesta dinero.
- **Lees a la izquierda, ejecutas a la derecha.** La web lleva una terminal real con Terraform, OpenTofu, TFLint, Trivy y terraform-docs. Ábrela con <kbd>Ctrl</kbd> + <kbd>`</kbd> sin salir de la lección.
- **Al día con Terraform 1.17.** Bloques `import`, `moved` y `removed`, `terraform query`, acciones, `terraform test` con *mocks*, valores efímeros y argumentos *write-only*, bloqueo nativo del estado en S3…
- **Aprendizaje que se comprueba.** Cuestionario corregido al final de cada módulo, retos con solución y tu progreso guardado en el navegador.
- **De cero a producción.** El proyecto final despliega una plataforma completa (red, PostgreSQL, réplicas, balanceador, S3, DynamoDB y SQS) en dos entornos, con estado remoto, pruebas y un `Makefile`.

## Empezar en un minuto

Necesitas **Docker con Compose v2** (Docker Desktop en Windows o macOS, Docker Engine en Linux), unos 4 GB de RAM libres y 3 GB de disco.

```bash
git clone https://github.com/SalmeronDevZone/curso-terraform.git
cd curso-terraform
docker compose up -d --build
```

La primera vez tarda unos minutos en construir las imágenes. Después:

1. Abre **http://localhost:8080** y entra en el módulo 00.
2. Pulsa <kbd>Ctrl</kbd> + <kbd>`</kbd> (o el botón **Terminal**) para abrir la terminal del laboratorio.
3. Escribe `lab check` para comprobar que Docker, el AWS simulado y el Registry de Terraform responden.

Para pararlo:

```bash
docker compose down        # tus laboratorios siguen en ./labs
docker compose down -v     # además borra la caché de providers
```

## Así se ve

<img src="docs/capturas/terminal.png" alt="Lección del módulo 05 con la terminal abierta a la derecha, mostrando la salida de terraform plan: 11 recursos que crear en el AWS simulado" width="100%">

<sub>La terminal vive junto a la lección. Aquí, el `terraform plan` del laboratorio 05: una VPC con subredes y reglas de seguridad en el AWS simulado.</sub>

<table>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/capturas/leccion.png" alt="Lección del módulo 13 explicando por qué renombrar un recurso destruye y recrea el objeto, con un plan coloreado">
      <br><sub><b>Planes reales, explicados.</b> Qué significa cada línea y por qué un renombrado puede costarte los datos.</sub>
    </td>
    <td width="50%" valign="top">
      <img src="docs/capturas/cuestionario.png" alt="Cuestionario corregido con una respuesta acertada en verde y otra fallada en rojo, cada una con su explicación">
      <br><sub><b>Autoevaluación.</b> Cada módulo termina con un cuestionario que explica la respuesta correcta.</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/capturas/buscador.png" alt="Buscador del curso abierto con la búsqueda «bloque moved» y resultados de varios módulos">
      <br><sub><b>Buscador instantáneo.</b> <kbd>Ctrl</kbd> + <kbd>K</kbd> busca en las más de 300 secciones del curso.</sub>
    </td>
    <td width="50%" valign="top" align="center">
      <img src="docs/capturas/movil.png" alt="La portada en tema oscuro y una lección en tema claro en la pantalla de un móvil" width="62%">
      <br><sub><b>Tema claro y oscuro, también en el móvil.</b> Para repasar la teoría en cualquier parte.</sub>
    </td>
  </tr>
</table>

## Temario

Unas **20 horas** en cinco etapas. Cada módulo tiene teoría, laboratorio y cuestionario.

| Etapa | # | Módulo | En el laboratorio | Tiempo |
|---|---|---|---|---|
| **Fundamentos** | 00 | Bienvenida y laboratorio | Tu primer `apply` y un recorrido por el entorno | 25 min |
| | 01 | Infraestructura como código | *(solo teoría)* Declarativo frente a imperativo, y dónde encaja Terraform | 45 min |
| | 02 | Primeros pasos | El ciclo completo `init` → `plan` → `apply` → `destroy` | 1 h |
| | 03 | El lenguaje HCL | Tipos y expresiones con `terraform console`; `fmt` y `validate` sobre código con errores | 1 h |
| **El núcleo** | 04 | Providers | Docker y AWS en el mismo proyecto, versiones y *lock file* | 55 min |
| | 05 | Recursos, data sources y dependencias | Una VPC con subredes y reglas de seguridad; el grafo con Graphviz | 1 h 10 min |
| | 06 | Variables, outputs y locals | Una web nginx parametrizada, con validaciones y `.tfvars` | 1 h 5 min |
| | 07 | Expresiones y funciones | `for`, condicionales, `templatefile` y `jsonencode` en acción | 1 h 15 min |
| | 08 | Meta-argumentos y ciclo de vida | `count` frente a `for_each`, `lifecycle` y condiciones | 1 h 15 min |
| **Estado y organización** | 09 | El estado de Terraform | Inspeccionar el estado, provocar *drift* y repararlo | 1 h 10 min |
| | 10 | Backends y estado remoto | Estado en S3 con bloqueo nativo y `terraform_remote_state` | 1 h |
| | 11 | Módulos | Un módulo propio y otro del Terraform Registry | 1 h 20 min |
| | 12 | Workspaces y múltiples entornos | El mismo código en `dev` y `prod`, de dos formas distintas | 50 min |
| **Profesional** | 13 | Importar y refactorizar | Traer recursos creados a mano; `moved` y `removed` sin destruir nada | 1 h |
| | 14 | Provisioners y acciones | Configurar un servidor SSH y registrar despliegues | 45 min |
| | 15 | Calidad, pruebas y secretos | TFLint, Trivy, `terraform test` con *mocks* y secretos fuera del estado | 1 h 20 min |
| | 16 | Trabajo en equipo y CI/CD | Un *pipeline* local con políticas sobre el plan, y su versión para GitHub Actions | 1 h |
| **Héroe** | 17 | Proyecto final | Una plataforma completa en dos entornos, con estado remoto, pruebas y `Makefile` | 2 h 30 min |

Y cuatro **anexos** de consulta: chuleta de comandos, errores frecuentes con su solución, glosario y una guía para preparar la certificación **Terraform Associate (004)** con simulacro incluido.

## Cómo funciona

Tres contenedores, todos escuchando solo en `127.0.0.1`:

```mermaid
flowchart LR
  nav["Tu navegador<br/>localhost:8080"] --> web["web · nginx<br/>lecciones, buscador y progreso"]
  web -- "/terminal/ por WebSocket" --> lab["lab · ttyd + tmux<br/>Terraform, OpenTofu, TFLint, Trivy…"]
  lab -- "API de AWS" --> moto["moto · AWS simulado<br/>S3, DynamoDB, SQS, VPC, SSM…"]
  lab -- "docker.sock" --> host["Docker de tu equipo<br/>contenedores de los labs"]
  disco[("./labs<br/>en tu disco")] -.- lab
```

- **`web`** genera la web estática a partir de los Markdown de `content/` (con resaltado de sintaxis y diagramas prerenderizados) y la sirve con nginx, que además hace de proxy hacia la terminal.
- **`lab`** es la terminal. Todas las pestañas comparten la misma sesión de tmux, así que no pierdes nada al cambiar de lección. La carpeta `labs/` se monta desde tu disco: puedes editar los ejercicios con tu editor habitual mientras los ejecutas.
- **`moto`** emula la API de AWS. Los providers de Terraform se configuran para hablar con él, con las credenciales de prueba `test`/`test`.

### Herramientas incluidas

| Herramienta | Versión | Para qué |
|---|---|---|
| Terraform | 1.17.3 | La protagonista |
| OpenTofu | 1.13.12 | La alternativa abierta, para comparar |
| TFLint | 0.66.0 | Análisis estático y buenas prácticas |
| Trivy | 0.77.0 | Detección de configuraciones inseguras |
| terraform-docs | 0.25.1 | Documentación automática de módulos |
| AWS CLI, Docker CLI, Graphviz, jq, tmux | — | Inspeccionar lo que crea Terraform |

### El comando `lab`

| Comando | Qué hace |
|---|---|
| `lab list` | Lista los laboratorios |
| `lab go 05` | Entra en la carpeta del laboratorio 05 |
| `lab check` | Comprueba Docker, el AWS simulado y el acceso al Registry |
| `lab clean 05` | Borra `.terraform`, el estado local y los planes del laboratorio 05 |
| `lab docker-clean` | Elimina los contenedores, redes y volúmenes creados por el curso |
| `lab aws-reset` | Vacía todos los recursos del AWS simulado |

## Estructura del repositorio

```text
.
├── docker-compose.yml
├── docker/
│   ├── lab/            # imagen de la terminal: Dockerfile, bashrc, comando lab, tmux
│   └── web/            # imagen de la web: build con Node y nginx
├── content/
│   ├── course.json     # título, etapas y anexos
│   ├── modulos/        # una lección por archivo Markdown
│   └── anexos/
├── web/                # generador del sitio: build.mjs, plantillas, CSS y JS
├── labs/               # los laboratorios, con sus soluciones
└── docs/capturas/      # imágenes de este README
```

## Puertos

| Puerto | Uso |
|---|---|
| 8080 | Web del curso |
| 7681 | Terminal a pantalla completa (http://localhost:7681/terminal/) |
| 5050 | Moto, con su panel en http://localhost:5050/moto-api/ |
| 8081–8115 y 2214 | Contenedores que crean los laboratorios (cada lección indica el suyo) |

Si alguno está ocupado en tu equipo, cámbialo en `docker-compose.yml` o en el laboratorio correspondiente.

## Solución de problemas

| Síntoma | Solución |
|---|---|
| La terminal muestra «Terminal no disponible» | El servicio `lab` aún arranca o se ha detenido: revisa `docker compose ps` y `docker compose logs lab`. |
| `Cannot connect to the Docker daemon` en un laboratorio | El contenedor no ve el socket de Docker. En Docker Desktop para macOS, activa *Settings → Advanced → Allow the default Docker socket to be used*. |
| `port is already allocated` | Otro contenedor usa ese puerto: búscalo con `docker ps --format '{{.Names}} {{.Ports}}'`. |
| Un laboratorio de AWS se comporta de forma extraña | Vacía el AWS simulado con `lab aws-reset` y borra el estado local con `lab clean NN`. |
| `terraform init` no descarga providers | No hay acceso a `registry.terraform.io`. Si estás detrás de un proxy, añade `HTTPS_PROXY` al servicio `lab`. |

El anexo *Errores frecuentes* de la web amplía esta tabla con los errores de Terraform más habituales.

## Seguridad

- Los servicios del curso solo escuchan en `127.0.0.1`: no son accesibles desde otras máquinas.
- El servicio `lab` monta `/var/run/docker.sock` para que los laboratorios puedan crear contenedores. Eso le da control total sobre el Docker de tu equipo, así que usa el curso en tu máquina de desarrollo, no en un servidor compartido.
- Los contenedores que crean los laboratorios publican sus puertos como lo haría Docker por defecto. Destrúyelos al terminar cada laboratorio con `terraform destroy` o `lab docker-clean`.
- Las credenciales de AWS del curso (`test`/`test`) solo sirven para Moto: no se crea nada en ninguna nube real.

## Modificar el contenido

Las lecciones son archivos Markdown en `content/modulos/`. Tras editarlas, reconstruye la web:

```bash
docker compose up -d --build web
```

O trabaja en local con Node 24:

```bash
cd web && npm ci && node build.mjs     # genera web/dist
```

Además del Markdown habitual, las lecciones admiten bloques especiales (`::: note`, `::: lab`, `::: challenge`, `::: solution`…) y bloques de código `console`, `plan`, `tree`, `mermaid` y `quiz`. Las lecciones existentes sirven de ejemplo de cada uno.

## Aviso

Curso independiente, sin relación con HashiCorp ni con IBM. Terraform, HCP Terraform y Sentinel son marcas de HashiCorp.
