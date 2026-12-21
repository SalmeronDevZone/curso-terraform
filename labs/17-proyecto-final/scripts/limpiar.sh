#!/usr/bin/env bash
# Destruye los entornos, vacía el bucket del estado (todas sus versiones)
# y destruye el bootstrap. Deja el proyecto como al principio.
set -uo pipefail
cd "$(dirname "$0")/.."
B=curso-17-tfstate

for e in prod dev; do
  if [ -d "entornos/$e/.terraform" ]; then
    echo "→ destroy $e"
    terraform -chdir="entornos/$e" destroy -auto-approve -input=false || echo "   (sin recursos o sin backend)"
  fi
done

# Un bucket versionado solo puede borrarse vacío: hay que eliminar TODAS las versiones.
if aws s3api head-bucket --bucket "$B" 2>/dev/null; then
  echo "→ vaciando todas las versiones de s3://$B"
  aws s3api list-object-versions --bucket "$B" --output json \
    | jq '{Objects: ([.Versions[]?, .DeleteMarkers[]?] | map({Key, VersionId})), Quiet: true}' > /tmp/borrar-17.json
  if [ "$(jq '.Objects | length' /tmp/borrar-17.json)" -gt 0 ]; then
    aws s3api delete-objects --bucket "$B" --delete file:///tmp/borrar-17.json >/dev/null
  fi
  echo "→ destroy bootstrap"
  terraform -chdir=bootstrap destroy -auto-approve -input=false
fi

# Borra solo directorios de trabajo y estados locales de este proyecto.
rm -rf bootstrap/.terraform bootstrap/.terraform.lock.hcl bootstrap/terraform.tfstate*
rm -rf entornos/dev/.terraform entornos/prod/.terraform entornos/dev/tfplan entornos/prod/tfplan
rm -f entornos/dev/.terraform.lock.hcl entornos/prod/.terraform.lock.hcl
rm -rf modulos/balanceador/.terraform modulos/balanceador/.terraform.lock.hcl
echo "Proyecto final limpio."
