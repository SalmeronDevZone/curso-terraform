# Solución: la misma infraestructura, reorganizada sin destruir nada.
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 4.7"
    }
  }
}

provider "aws" {
  region                      = "us-east-1"
  s3_use_path_style           = true
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
}

provider "docker" {
  host = "unix:///var/run/docker.sock"
}

# 1 y 2. El bucket de facturas ahora vive en un módulo. Los moved encadenados
# conservan el historial: b1 → facturas → module.facturas.
module "facturas" {
  source = "./modulos/almacen"
  nombre = "curso-13-facturas"
}

moved {
  from = aws_s3_bucket.b1
  to   = aws_s3_bucket.facturas
}

moved {
  from = aws_s3_bucket.facturas
  to   = module.facturas.aws_s3_bucket.this
}

moved {
  from = aws_s3_bucket_public_access_block.b1
  to   = module.facturas.aws_s3_bucket_public_access_block.this
}

# 3. Terraform deja de gestionar el bucket temporal, pero no lo borra.
removed {
  from = aws_s3_bucket.tmp

  lifecycle {
    destroy = false
  }
}

resource "docker_image" "nginx" {
  name         = "nginx:1.29-alpine"
  keep_locally = true
}

resource "docker_container" "web" {
  name  = "curso-13-web"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = 8100
  }

  labels {
    label = "curso"
    value = "terraform"
  }
}
