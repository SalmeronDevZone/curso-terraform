# Recursos, data sources y dependencias

Laboratorio del **módulo 05**. Las instrucciones completas están en la web del curso.

- `data.tf`: data sources que leen información existente.
- `red.tf`: una VPC completa con dependencias implícitas.
- `logs.tf`: un bucket al que añadirás una dependencia explícita.
- `solucion/`: solución de los retos.

```bash
terraform init && terraform apply
terraform graph | dot -Tsvg > grafo.svg
```
