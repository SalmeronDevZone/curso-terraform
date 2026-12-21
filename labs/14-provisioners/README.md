# Provisioners

Laboratorio del **módulo 14**. Las instrucciones completas están en la web del curso.

- `main.tf`: un servidor SSH en un contenedor (puerto 2214), configurado con los
  provisioners `file` y `remote-exec`, y un `terraform_data` con `local-exec`
  que anota cada despliegue en `despliegues.log`.
- `scripts/configurar.sh`: el script que se ejecuta dentro del servidor.
- `solucion/`: solución del reto (`null_resource` → `terraform_data` con `moved`).
