# Paso 2: otra configuración, con su propio estado remoto, que LEE los outputs
# de la red mediante terraform_remote_state.
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  backend "s3" {
    key = "app/terraform.tfstate"
  }
}

provider "aws" {
  region = "us-east-1"

  # Ajustes solo para el emulador Moto.
  s3_use_path_style           = true
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
}

data "terraform_remote_state" "red" {
  backend = "s3"

  config = {
    bucket = "curso-10-tfstate"
    key    = "red/terraform.tfstate"
    region = "us-east-1"

    # Ajustes solo para el emulador Moto.
    use_path_style              = true
    skip_credentials_validation = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
  }
}

resource "aws_security_group" "app" {
  name        = "curso-10-app"
  description = "Grupo de seguridad de la aplicacion"
  vpc_id      = data.terraform_remote_state.red.outputs.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "https_interno" {
  security_group_id = aws_security_group.app.id
  cidr_ipv4         = data.terraform_remote_state.red.outputs.cidr
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

output "security_group" {
  value = aws_security_group.app.id
}

output "vpc_leida" {
  value = data.terraform_remote_state.red.outputs.vpc_id
}
