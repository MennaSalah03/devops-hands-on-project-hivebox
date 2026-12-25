resource "aws_s3_bucket" "app" {
  bucket = var.bucket_name
}

resource "aws_elasticache_replication_group" "cache" {
  replication_group_id = var.cache_name
  description          = "HiveBox cache"
  engine               = "valkey"
  node_type            = "cache.t4g.micro"
  num_cache_clusters   = 1
  port                 = 6379
}