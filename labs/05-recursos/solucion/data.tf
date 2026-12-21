# Data sources: LEEN información que ya existe. No crean ni gestionan nada.

# Zonas de disponibilidad de la región configurada.
data "aws_availability_zones" "disponibles" {
  state = "available"
}

# Identidad con la que se ejecuta Terraform (cuenta, ARN).
data "aws_caller_identity" "actual" {}

# Región del provider.
data "aws_region" "actual" {}

# La VPC por defecto que AWS (y Moto) crean en cada región.
data "aws_vpc" "por_defecto" {
  default = true
}
