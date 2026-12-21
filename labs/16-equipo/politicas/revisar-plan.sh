#!/usr/bin/env bash
# Políticas de la organización, comprobadas sobre el plan en JSON.
# Uso: revisar-plan.sh plan.json
# Variables: PERMITIR_DESTRUIR=1 autoriza planes que destruyen recursos.
set -uo pipefail

PLAN="${1:?Uso: revisar-plan.sh plan.json}"
fallos=0

ok()    { printf '  \e[32m✓\e[0m %s\n' "$1"; }
fallo() { printf '  \e[31m✗\e[0m %s\n' "$1"; fallos=$((fallos + 1)); }

# 1. Nada se destruye sin autorización explícita.
destruidos=$(jq -r '[.resource_changes[]
  | select(.change.actions | index("delete")) | .address] | join(", ")' "$PLAN")
if [[ -z "$destruidos" ]]; then
  ok "El plan no destruye recursos"
elif [[ "${PERMITIR_DESTRUIR:-0}" == "1" ]]; then
  ok "Destrucción autorizada (PERMITIR_DESTRUIR=1): $destruidos"
else
  fallo "El plan destruye: $destruidos (exporta PERMITIR_DESTRUIR=1 si es intencionado)"
fi

# 2. Todos los contenedores llevan la etiqueta curso=terraform.
sin_etiqueta=$(jq -r '[.resource_changes[]
  | select(.type == "docker_container" and (.change.actions | index("delete") | not))
  | select([.change.after.labels[]? | select(.label == "curso" and .value == "terraform")] | length == 0)
  | .address] | join(", ")' "$PLAN")
if [[ -z "$sin_etiqueta" ]]; then
  ok "Todos los contenedores tienen la etiqueta curso=terraform"
else
  fallo "Contenedores sin la etiqueta curso=terraform: $sin_etiqueta"
fi

# 3. Cada bucket S3 tiene su bloqueo de acceso público.
buckets=$(jq '[.planned_values.root_module.resources[]? | select(.type == "aws_s3_bucket")] | length' "$PLAN")
bloqueos=$(jq '[.planned_values.root_module.resources[]? | select(.type == "aws_s3_bucket_public_access_block")] | length' "$PLAN")
if (( buckets <= bloqueos )); then
  ok "Buckets con bloqueo de acceso público: $buckets de $buckets"
else
  fallo "Buckets con bloqueo de acceso público: $bloqueos de $buckets"
fi

# 4. Los puertos publicados están en el rango del curso (8080-8199).
puertos=$(jq -r '[.planned_values.root_module.resources[]?
  | select(.type == "docker_container") | .values.ports[]?.external
  | select(. < 8080 or . > 8199)] | map(tostring) | join(", ")' "$PLAN")
if [[ -z "$puertos" ]]; then
  ok "Los puertos publicados están entre 8080 y 8199"
else
  fallo "Puertos fuera del rango permitido: $puertos"
fi

exit $(( fallos > 0 ))
