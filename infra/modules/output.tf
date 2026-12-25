output "bucket_name" {
  value = aws_s3_bucket.app.bucket
}

output "cache_host" {
  value = aws_elasticache_replication_group.cache.primary_endpoint_address
}

output "cache_port" {
  value = aws_elasticache_replication_group.cache.port
}