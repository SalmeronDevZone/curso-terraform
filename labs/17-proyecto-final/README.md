# Proyecto final: plataforma web completa

Laboratorio del **módulo 17**. Las instrucciones completas están en la web del curso.

```text
balanceador nginx ──► réplicas de la app ──► PostgreSQL (red interna, volumen)
     :8110 dev              (whoami)          + S3, DynamoDB y SQS en Moto
     :8115 prod
```

Flujo rápido (`make` sin argumentos muestra la ayuda):

```bash
make bootstrap          # bucket del estado remoto (una vez)
make init plan apply    # entorno dev
make probar             # reparto de peticiones entre réplicas
make init plan apply ENV=prod
make calidad test       # fmt, validate, tflint, trivy y terraform test
make limpiar            # destruye todo
```

Si un puerto ya está en uso en tu equipo, cámbialo en `entornos/<entorno>/terraform.tfvars`.
