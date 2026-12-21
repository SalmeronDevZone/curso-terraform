# Configuración parcial del backend S3, compartida por todos los entornos.
# Se pasa con: terraform init -backend-config=../backend.hcl
bucket       = "curso-17-tfstate"
region       = "us-east-1"
encrypt      = true
use_lockfile = true

# Ajustes necesarios SOLO para el emulador Moto. En AWS real se eliminan.
use_path_style              = true
skip_credentials_validation = true
skip_requesting_account_id  = true
skip_metadata_api_check     = true
