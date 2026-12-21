#!/usr/bin/env bash
# Borra los recursos heredados que queden (importados o no) y el estado local.
aws s3 rb s3://curso-13-legado --force 2>/dev/null
aws dynamodb delete-table --table-name curso-13-sesiones >/dev/null 2>&1
docker rm -f curso-13-legado >/dev/null 2>&1
docker network rm curso-13-red >/dev/null 2>&1
rm -rf .terraform .terraform.lock.hcl terraform.tfstate* generado.tf
echo "Limpio."
