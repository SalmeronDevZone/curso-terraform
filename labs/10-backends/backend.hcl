# Configuración parcial del backend S3, compartida por 01-red y 02-app.
# Se pasa con: terraform init -backend-config=../backend.hcl
bucket       = "curso-10-tfstate"
region       = "us-east-1"
encrypt      = true
use_lockfile = true # bloqueo nativo con un objeto .tflock en S3 (Terraform 1.10+)

# Ajustes necesarios SOLO para el emulador Moto. En AWS real se eliminan.
use_path_style              = true
skip_credentials_validation = true
skip_requesting_account_id  = true
skip_metadata_api_check     = true
