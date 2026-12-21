# Trabajo en equipo y CI/CD

Laboratorio del **módulo 16**. Las instrucciones completas están en la web del curso.

- `pipeline.sh`: pipeline local con las etapas de un CI (fmt → validate → tflint →
  trivy → plan → políticas → apply opcional). Uso: `./pipeline.sh [--aplicar]`.
- `politicas/revisar-plan.sh`: políticas sobre el plan en JSON (`terraform show -json`).
- `infra/`: la configuración que recorre el pipeline (web en http://localhost:8102).
- `ejemplos/`: workflow de GitHub Actions, `.gitignore` y pre-commit para tu proyecto.
