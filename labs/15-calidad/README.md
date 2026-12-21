# Calidad, pruebas y secretos

Laboratorio del **módulo 15**. Las instrucciones completas están en la web del curso.

- `defectuoso/`: código con problemas a propósito para `fmt`, `validate`, `tflint` y `trivy`.
  Versión corregida en `solucion/defectuoso/`.
- `modulos/bucket/`: módulo con pruebas en `tests/` (unitarias con `mock_provider`
  e integración contra Moto). Ejecuta `terraform init && terraform test`.
- `app/`: usa el módulo, un bloque `check`, un recurso efímero y argumentos write-only.
  Necesita `export TF_VAR_token_api=...`. La web responde en http://localhost:8101.
