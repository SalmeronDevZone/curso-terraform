# Primeros pasos: tu primer proyecto

Laboratorio del **módulo 02**. Las instrucciones completas están en la web del curso.

- `main.tf`: proyecto de partida (random_pet + local_file).
- `solucion/`: solución del reto (añade random_integer).

```bash
terraform init && terraform validate && terraform plan -out=primero.tfplan
terraform apply primero.tfplan
terraform state list
terraform destroy
```
