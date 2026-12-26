module "hivebox" {
  source      = "../../modules/"
  bucket_name = "floci-terraform-example"
  cache_name  = "hivebox-cache"
}

output "bucket_name" {
  value = module.hivebox.bucket_name
}

output "cache_host" {
  value = module.hivebox.cache_host
}

output "cache_port" {
  value = module.hivebox.cache_port
}