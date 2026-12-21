# Una configuración que funciona, pero con nombres poco descriptivos.
# Vas a reorganizarla sin destruir ni recrear nada.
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

resource "aws_s3_bucket" "b1" {
  bucket = "curso-13-facturas"
}

resource "aws_s3_bucket_public_access_block" "b1" {
  bucket = aws_s3_bucket.b1.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket" "tmp" {
  bucket = "curso-13-temporal"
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
