# Una red completa: cada referencia entre recursos crea una dependencia implícita.

resource "aws_vpc" "principal" {
  cidr_block           = "10.20.0.0/16"
  enable_dns_hostnames = true

  # Reto 1: dependencia explícita. La VPC no referencia al bucket, pero debe
  # crearse después de que los logs estén listos (y destruirse antes).
  depends_on = [aws_s3_bucket_versioning.logs]

  tags = {
    Name = "curso-05"
  }
}

resource "aws_internet_gateway" "principal" {
  vpc_id = aws_vpc.principal.id # depende de la VPC

  tags = {
    Name = "curso-05"
  }
}

resource "aws_subnet" "publica" {
  vpc_id                  = aws_vpc.principal.id
  cidr_block              = "10.20.1.0/24"
  availability_zone       = data.aws_availability_zones.disponibles.names[0]
  map_public_ip_on_launch = true

  tags = {
    Name = "curso-05-publica"
  }
}

resource "aws_subnet" "privada" {
  vpc_id            = aws_vpc.principal.id
  cidr_block        = "10.20.2.0/24"
  availability_zone = data.aws_availability_zones.disponibles.names[1]

  tags = {
    Name = "curso-05-privada"
  }
}

resource "aws_route_table" "publica" {
  vpc_id = aws_vpc.principal.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.principal.id
  }

  tags = {
    Name = "curso-05-publica"
  }
}

resource "aws_route_table_association" "publica" {
  subnet_id      = aws_subnet.publica.id
  route_table_id = aws_route_table.publica.id
}

resource "aws_security_group" "web" {
  name        = "curso-05-web"
  description = "Trafico HTTP y HTTPS de entrada"
  vpc_id      = aws_vpc.principal.id
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  security_group_id = aws_security_group.web.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_ingress_rule" "https" {
  security_group_id = aws_security_group.web.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

# Reto 2: una subred por cada zona de disponibilidad adicional, usando el data source.
resource "aws_subnet" "extra" {
  vpc_id            = aws_vpc.principal.id
  cidr_block        = "10.20.3.0/24"
  availability_zone = data.aws_availability_zones.disponibles.names[2]

  tags = {
    Name = "curso-05-extra"
  }
}
