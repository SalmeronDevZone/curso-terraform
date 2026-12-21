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

variable "version_web" {
  description = "Versión publicada en la página de inicio"
  type        = string
  default     = "1.0.0"
}

resource "aws_s3_bucket" "artefactos" {
  bucket = "curso-16-artefactos"
}

resource "aws_s3_bucket_public_access_block" "artefactos" {
  bucket = aws_s3_bucket.artefactos.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "docker_image" "nginx" {
  name         = "nginx:1.29-alpine"
  keep_locally = true
}

resource "docker_container" "web" {
  name  = "curso-16-web"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = 8102
  }

  upload {
    file    = "/usr/share/nginx/html/index.html"
    content = "<h1>Versión ${var.version_web}</h1>"
  }

  labels {
    label = "curso"
    value = "terraform"
  }
}

output "url" {
  value = "http://localhost:8102"
}
