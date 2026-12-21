# --- Un módulo público del Terraform Registry ----------------------------------
# https://registry.terraform.io/modules/terraform-aws-modules/s3-bucket/aws
module "publico" {
  source  = "terraform-aws-modules/s3-bucket/aws"
  version = "~> 5.0"

  bucket = "curso-11-registro"

  versioning = {
    enabled = true
  }
}
