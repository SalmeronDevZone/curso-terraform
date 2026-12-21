output "url_blog" {
  value = module.blog.url
}

output "urls_sitios" {
  value = { for nombre, m in module.sitios : nombre => m.url }
}

output "buckets" {
  value = [module.assets.arn, module.backups.arn]
}

output "bucket_registro" {
  value = module.publico.s3_bucket_arn
}
