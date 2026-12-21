# Proyecto final: atajos para las operaciones habituales.
# Uso: make <objetivo> [ENV=dev|prod]      (por defecto ENV=dev)
ENV ?= dev
TF  := terraform -chdir=entornos/$(ENV)

.DEFAULT_GOAL := ayuda
.PHONY: ayuda bootstrap init plan apply output calidad test probar psql destroy limpiar

ayuda: ## Muestra esta ayuda
	@grep -E '^[a-z]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  \033[35m%-10s\033[0m %s\n", $$1, $$2}'

bootstrap: ## Crea el bucket del estado remoto (una sola vez)
	terraform -chdir=bootstrap init -input=false
	terraform -chdir=bootstrap apply -auto-approve -input=false

init: ## Inicializa el entorno con el backend remoto
	$(TF) init -input=false -backend-config=../backend.hcl

plan: ## Planifica el entorno y guarda el plan
	$(TF) plan -input=false -out=tfplan

apply: ## Aplica el último plan guardado
	$(TF) apply -input=false tfplan

output: ## Muestra las salidas del entorno
	$(TF) output

calidad: ## fmt, validate, tflint y trivy sobre todo el proyecto
	terraform fmt -check -recursive
	$(TF) validate
	tflint --recursive
	trivy config --quiet --exit-code 1 --severity HIGH,CRITICAL modulos

test: ## Pruebas del módulo balanceador
	terraform -chdir=modulos/balanceador init -input=false >/dev/null
	terraform -chdir=modulos/balanceador test

probar: ## Hace 6 peticiones al balanceador y muestra qué réplica responde
	@P=$$($(TF) output -raw url | sed 's/.*://'); \
	for i in 1 2 3 4 5 6; do \
	  curl -s "http://host.docker.internal:$$P/" | grep -m1 '^Name:'; \
	done

psql: ## Abre psql en la base de datos del entorno
	docker exec -it curso-17-$(ENV)-db psql -U app -d plataforma

destroy: ## Destruye el entorno
	$(TF) destroy -input=false

limpiar: ## Destruye todos los entornos y el bucket del estado
	./scripts/limpiar.sh
