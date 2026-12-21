# Paso 1: una red que empieza con estado local y migrarás al backend S3.
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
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

resource "aws_vpc" "principal" {
  cidr_block = "10.30.0.0/16"

  tags = {
    Name = "curso-10"
  }
}

resource "aws_subnet" "app" {
  vpc_id     = aws_vpc.principal.id
  cidr_block = "10.30.1.0/24"

  tags = {
    Name = "curso-10-app"
  }
}

# Estos outputs los leerá otra configuración (02-app) desde el estado remoto.
output "vpc_id" {
  value = aws_vpc.principal.id
}

output "subnet_app_id" {
  value = aws_subnet.app.id
}

output "cidr" {
  value = aws_vpc.principal.cidr_block
}
