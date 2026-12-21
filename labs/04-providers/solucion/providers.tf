# --- Docker -----------------------------------------------------------------
# Habla con el Docker de tu equipo a través del socket montado en el laboratorio.
provider "docker" {
  host = "unix:///var/run/docker.sock"
}

# --- AWS (configuración por defecto) ----------------------------------------
# El endpoint de Moto llega por la variable de entorno AWS_ENDPOINT_URL, y las
# credenciales por AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY. Nunca en el código.
provider "aws" {
  region = "us-east-1"

  # Ajustes necesarios SOLO para el emulador Moto. En AWS real se eliminan.
  s3_use_path_style           = true
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
}

# --- AWS (segunda configuración, con alias) ---------------------------------
provider "aws" {
  alias  = "europa"
  region = "eu-west-1"

  s3_use_path_style           = true
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
}
