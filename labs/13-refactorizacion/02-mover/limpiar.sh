#!/usr/bin/env bash
# Destruye lo gestionado y borra el bucket que dejaste de gestionar con removed.
terraform destroy -auto-approve >/dev/null 2>&1
aws s3 rb s3://curso-13-temporal --force 2>/dev/null
aws s3 rb s3://curso-13-facturas --force 2>/dev/null
docker rm -f curso-13-web >/dev/null 2>&1
rm -rf .terraform .terraform.lock.hcl terraform.tfstate*
echo "Limpio."
