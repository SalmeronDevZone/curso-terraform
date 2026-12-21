# --- count ---------------------------------------------------------------------
# Un bucket por cada elemento de la lista, identificado por su POSICIÓN.
resource "aws_s3_bucket" "con_count" {
  count  = length(var.colas)
  bucket = "curso-08-count-${var.colas[count.index]}"
}

# --- for_each ------------------------------------------------------------------
# Un bucket por cada elemento del set, identificado por su VALOR.
resource "aws_s3_bucket" "con_for_each" {
  for_each = toset(var.colas)
  bucket   = "curso-08-foreach-${each.key}"
}
