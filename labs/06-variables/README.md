# Variables, outputs y locals

Laboratorio del **módulo 06**. Las instrucciones completas están en la web del curso.

```bash
export TF_VAR_token_api="un-secreto-de-prueba"
terraform init
terraform apply -var-file=entornos/dev.tfvars    # http://localhost:8082
terraform output
terraform output -raw token
terraform destroy -var-file=entornos/dev.tfvars
```
