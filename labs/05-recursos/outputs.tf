output "cuenta" {
  value = data.aws_caller_identity.actual.account_id
}

output "region" {
  value = data.aws_region.actual.region
}

output "zonas" {
  value = data.aws_availability_zones.disponibles.names
}

output "vpc_por_defecto" {
  description = "La VPC por defecto, leída con un data source (no la gestionamos)"
  value       = data.aws_vpc.por_defecto.cidr_block
}

output "vpc_id" {
  value = aws_vpc.principal.id
}

output "subredes" {
  value = {
    publica = aws_subnet.publica.id
    privada = aws_subnet.privada.id
  }
}
