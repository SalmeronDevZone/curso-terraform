resource "aws_s3_bucket" "america" {
  bucket = "curso-04-america"
}

resource "aws_s3_bucket" "europa" {
  provider = aws.europa
  bucket   = "curso-04-europa"
}

# Reto: desde la versión 6 del provider de AWS, la mayoría de los recursos aceptan
# el argumento "region", que sobrescribe la región del provider sin necesitar alias.
resource "aws_s3_bucket" "asia" {
  region = "ap-southeast-1"
  bucket = "curso-04-asia"
}
