# Solución del reto: count → for_each sin destruir nada.
# Copia este archivo sobre ../count.tf (y el outputs.tf de esta carpeta)
# con los buckets ya creados, y ejecuta "terraform plan".

resource "aws_s3_bucket" "con_count" {
  for_each = toset(var.colas)
  bucket   = "curso-08-count-${each.key}"
}

# Cada instancia indexada por posición pasa a tener una clave.
moved {
  from = aws_s3_bucket.con_count[0]
  to   = aws_s3_bucket.con_count["pedidos"]
}

moved {
  from = aws_s3_bucket.con_count[1]
  to   = aws_s3_bucket.con_count["facturas"]
}

moved {
  from = aws_s3_bucket.con_count[2]
  to   = aws_s3_bucket.con_count["envios"]
}

resource "aws_s3_bucket" "con_for_each" {
  for_each = toset(var.colas)
  bucket   = "curso-08-foreach-${each.key}"
}
