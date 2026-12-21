# Dependencia EXPLÍCITA: no hay ninguna referencia entre el bucket y la red, pero
# queremos que los logs existan antes de que se cree la red (por ejemplo, porque
# una herramienta externa empieza a escribir en él en cuanto aparece la VPC).
resource "aws_s3_bucket" "logs" {
  bucket = "curso-05-logs-${data.aws_caller_identity.actual.account_id}"
}

resource "aws_s3_bucket_versioning" "logs" {
  bucket = aws_s3_bucket.logs.id

  versioning_configuration {
    status = "Enabled"
  }
}
