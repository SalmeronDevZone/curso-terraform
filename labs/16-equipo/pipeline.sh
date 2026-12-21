#!/usr/bin/env bash
# Pipeline local: las mismas etapas que ejecutaría un sistema de CI.
# Uso: ./pipeline.sh [directorio] [--aplicar]
set -uo pipefail

DIR="infra"
APLICAR=0
for arg in "$@"; do
  case "$arg" in
    --aplicar) APLICAR=1 ;;
    *) DIR="$arg" ;;
  esac
done

RAIZ="$(cd "$(dirname "$0")" && pwd)"
cd "$RAIZ/$DIR" || exit 1

etapa() { printf '\n\e[1;35m▶ %s\e[0m\n' "$1"; }
falla() { printf '\n\e[1;31m✗ Pipeline detenido en: %s\e[0m\n' "$1"; exit 1; }

inicio=$(date +%s)

etapa "1/7 Formato"
terraform fmt -check -recursive || falla "formato (ejecuta terraform fmt)"

etapa "2/7 Inicialización"
terraform init -input=false -no-color >/dev/null || falla "init"
echo "ok"

etapa "3/7 Validación"
terraform validate || falla "validate"

etapa "4/7 Lint"
tflint --format compact || falla "tflint"
echo "ok"

etapa "5/7 Seguridad"
trivy config --quiet --exit-code 1 --severity HIGH,CRITICAL . || falla "trivy"

etapa "6/7 Plan"
terraform plan -input=false -out=tfplan -detailed-exitcode -no-color > plan.txt
codigo=$?
case $codigo in
  0) echo "Sin cambios." ;;
  2) grep -E '^Plan:' plan.txt ;;
  *) cat plan.txt; falla "plan" ;;
esac
terraform show -json tfplan > plan.json

etapa "7/7 Políticas"
"$RAIZ/politicas/revisar-plan.sh" plan.json || falla "políticas"

if (( APLICAR )); then
  if (( codigo == 0 )); then
    printf '\nNada que aplicar.\n'
  else
    etapa "Apply del plan revisado"
    terraform apply -input=false tfplan || falla "apply"
  fi
fi

printf '\n\e[1;32m✓ Pipeline completado en %ss\e[0m\n' "$(( $(date +%s) - inicio ))"
