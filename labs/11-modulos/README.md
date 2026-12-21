# Módulos

Laboratorio del **módulo 11**. Las instrucciones completas están en la web del curso.

- `modulos/sitio-web/`: módulo que despliega una web nginx en Docker.
- `modulos/bucket-seguro/`: módulo que crea un bucket S3 con cifrado, versionado y sin acceso público.
- `main.tf`: llama a los módulos (una vez, y varias con `for_each`).

Webs: http://localhost:8088, :8089 y :8090
