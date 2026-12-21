#!/usr/bin/env bash
# lab-cli: utilidades del laboratorio del curso de Terraform
set -euo pipefail

LABS_DIR="${LABS_DIR:-/workspace/labs}"
MOTO_URL="${AWS_ENDPOINT_URL:-http://moto:5000}"

c_ok=$'\e[38;5;84m'; c_err=$'\e[38;5;203m'; c_dim=$'\e[38;5;245m'; c_b=$'\e[1m'; c_0=$'\e[0m'

find_lab() {
  local n="${1:-}"
  [ -z "$n" ] && { echo "${c_err}Indica el número del laboratorio, por ejemplo: lab go 04${c_0}" >&2; return 1; }
  n=$(printf '%02d' "$((10#$n))" 2>/dev/null) || { echo "${c_err}'$1' no es un número de laboratorio${c_0}" >&2; return 1; }
  local d
  d=$(find "$LABS_DIR" -maxdepth 1 -mindepth 1 -type d -name "${n}-*" | head -n1)
  [ -z "$d" ] && { echo "${c_err}No existe el laboratorio ${n}. Usa 'lab list' para verlos.${c_0}" >&2; return 1; }
  echo "$d"
}

cmd_list() {
  echo "${c_b}Laboratorios disponibles${c_0}"
  for d in "$LABS_DIR"/[0-9][0-9]-*/; do
    local name; name=$(basename "$d")
    local title=""
    [ -f "$d/README.md" ] && title=$(grep -m1 '^# ' "$d/README.md" | sed 's/^# //')
    local mark="${c_dim}+${c_0}"
    if find "$d" -name terraform.tfstate -size +200c 2>/dev/null | grep -q .; then mark="${c_ok}●${c_0}"; fi
    printf "  %s %-28s %s\n" "$mark" "$name" "${c_dim}${title}${c_0}"
  done
  echo
  echo "${c_dim}● = tiene estado local con recursos. Entra con: lab go NN${c_0}"
}

cmd_check() {
  local ok=0
  printf "  terraform    "; terraform version | head -n1
  printf "  docker       "
  if docker info --format '{{.ServerVersion}}' >/dev/null 2>&1; then
    echo "${c_ok}conectado${c_0} (Docker Engine $(docker info --format '{{.ServerVersion}}'))"
  else
    echo "${c_err}sin acceso al socket de Docker${c_0} — revisa el volumen /var/run/docker.sock"; ok=1
  fi
  printf "  aws (moto)   "
  if curl -fs "$MOTO_URL/moto-api/" >/dev/null; then
    echo "${c_ok}conectado${c_0} ($MOTO_URL)"
  else
    echo "${c_err}no responde${c_0} en $MOTO_URL — ¿está arrancado el servicio 'moto'?"; ok=1
  fi
  printf "  internet     "
  if curl -fs -m 5 https://registry.terraform.io/.well-known/terraform.json >/dev/null; then
    echo "${c_ok}registry.terraform.io accesible${c_0}"
  else
    echo "${c_err}sin acceso al Registry${c_0} — terraform init no podrá descargar providers"; ok=1
  fi
  return $ok
}

cmd_clean() {
  local d; d=$(find_lab "${1:-}")
  echo "Limpiando ${c_b}$(basename "$d")${c_0} (.terraform, estado local, planes)…"
  find "$d" \( \( -name '.terraform' -o -name 'terraform.tfstate.d' \) -type d -prune -exec rm -rf {} + \) -o \
            \( -name 'terraform.tfstate*' -o -name '*.tfplan' -o -name 'tfplan' -o -name 'plan.json' \
               -o -name '.terraform.tfstate.lock.info' \) -type f -exec rm -f {} + 2>/dev/null || true
  echo "${c_ok}Hecho.${c_0} Si el laboratorio creó contenedores, ejecuta también: lab docker-clean"
}

cmd_aws_reset() {
  curl -fs -X POST "$MOTO_URL/moto-api/reset" >/dev/null \
    && echo "${c_ok}AWS simulado vaciado.${c_0} Recuerda que el estado de Terraform sigue creyendo que los recursos existen." \
    || { echo "${c_err}No se pudo contactar con $MOTO_URL${c_0}"; return 1; }
}

cmd_docker_clean() {
  local ids; ids=$(docker ps -aq --filter label=curso=terraform)
  if [ -z "$ids" ]; then echo "No hay contenedores del curso."; else docker rm -f $ids >/dev/null && echo "${c_ok}Contenedores del curso eliminados.${c_0}"; fi
  local nets; nets=$(docker network ls -q --filter label=curso=terraform)
  [ -n "$nets" ] && docker network rm $nets >/dev/null && echo "${c_ok}Redes del curso eliminadas.${c_0}"
  local vols; vols=$(docker volume ls -q --filter label=curso=terraform)
  [ -n "$vols" ] && docker volume rm $vols >/dev/null && echo "${c_ok}Volúmenes del curso eliminados.${c_0}"
  return 0
}

cmd_help() {
  cat <<EOF
${c_b}lab${c_0} — utilidades del laboratorio

  lab list            lista los laboratorios
  lab go NN           entra en la carpeta del laboratorio NN
  lab check           comprueba Docker, el AWS simulado y el acceso al Registry
  lab clean NN        borra .terraform, estado local y planes del laboratorio NN
  lab docker-clean    elimina contenedores, redes y volúmenes creados por el curso
  lab aws-reset       vacía todos los recursos del AWS simulado (Moto)
EOF
}

case "${1:-help}" in
  list|ls)       cmd_list ;;
  path)          find_lab "${2:-}" ;;
  check)         cmd_check ;;
  clean)         cmd_clean "${2:-}" ;;
  aws-reset)     cmd_aws_reset ;;
  docker-clean)  cmd_docker_clean ;;
  help|-h|--help) cmd_help ;;
  *) echo "${c_err}Comando desconocido: $1${c_0}"; cmd_help; exit 1 ;;
esac
