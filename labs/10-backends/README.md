# Backends y estado remoto

Laboratorio del **módulo 10**. Las instrucciones completas están en la web del curso.

1. `00-bootstrap/`: crea el bucket S3 del estado (con estado local).
2. `01-red/`: una red que empieza con estado local y migras a S3 (`backend.tf.ejemplo`).
3. `02-app/`: otra configuración que lee los outputs de la red con `terraform_remote_state`.

`backend.hcl` contiene la configuración parcial del backend compartida.
