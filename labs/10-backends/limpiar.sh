#!/usr/bin/env bash
# Limpia el laboratorio 10 en el orden correcto:
# primero lo que usa el backend, después el propio backend.
set -uo pipefail
cd "$(dirname "$0")"
B=curso-10-tfstate

for d in 02-app 01-red; do
  if [ -d "$d/.terraform" ]; then
    echo "→ destroy $d"
    (cd "$d" && terraform destroy -auto-approve -input=false) || echo "   (sin recursos o sin backend)"
  fi
done

# Un bucket versionado solo puede borrarse vacío: hay que eliminar TODAS las versiones.
if aws s3api head-bucket --bucket "$B" 2>/dev/null; then
  echo "→ vaciando todas las versiones de s3://$B"
  aws s3api list-object-versions --bucket "$B" --output json \
    | jq '{Objects: ([.Versions[]?, .DeleteMarkers[]?] | map({Key, VersionId})), Quiet: true}' > /tmp/borrar.json
  if [ "$(jq '.Objects | length' /tmp/borrar.json)" -gt 0 ]; then
    aws s3api delete-objects --bucket "$B" --delete file:///tmp/borrar.json >/dev/null
  fi
fi

echo "→ destroy 00-bootstrap"
(cd 00-bootstrap && terraform destroy -auto-approve -input=false)

# Deja 01-red como al principio, con el backend sin activar.
[ -f 01-red/backend.tf ] && mv 01-red/backend.tf 01-red/backend.tf.ejemplo
rm -rf */.terraform */terraform.tfstate* */.terraform.lock.hcl
echo "Laboratorio 10 limpio."
