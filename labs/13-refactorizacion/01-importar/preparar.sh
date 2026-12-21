#!/usr/bin/env bash
# Crea "infraestructura heredada": recursos que existen pero que Terraform no conoce.
set -euo pipefail

echo "→ Bucket S3 creado a mano (con un objeto dentro)"
aws s3 mb s3://curso-13-legado
echo "Datos antiguos" | aws s3 cp - s3://curso-13-legado/leeme.txt

echo "→ Tabla DynamoDB creada a mano"
aws dynamodb create-table --table-name curso-13-sesiones \
  --attribute-definitions AttributeName=id,AttributeType=S \
  --key-schema AttributeName=id,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST >/dev/null

echo "→ Red Docker creada con docker network create"
docker network create --label curso=terraform curso-13-red >/dev/null

echo "→ Contenedor creado con docker run"
docker run -d --name curso-13-legado -p 8099:80 \
  --label curso=terraform --restart unless-stopped nginx:1.29-alpine >/dev/null

echo "Listo. Nada de esto está en el estado de Terraform."
