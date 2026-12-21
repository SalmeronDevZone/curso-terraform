terraform {
  required_version = ">= 1.10"

  required_providers {
    # Provider de la comunidad: hay que indicar su origen (no está en "hashicorp/").
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 4.7"
    }
    # Provider oficial de AWS.
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}
