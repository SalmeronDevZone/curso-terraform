# Usa la configuración por defecto del provider aws (us-east-1).
resource "aws_s3_bucket" "america" {
  bucket = "curso-04-america"
}

# Usa la configuración con alias "europa" (eu-west-1).
resource "aws_s3_bucket" "europa" {
  provider = aws.europa
  bucket   = "curso-04-europa"
}
