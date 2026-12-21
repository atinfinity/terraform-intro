output "bucket_urls" {
  description = "用途ごとのバケットのURL"
  value       = { for key, bucket in google_storage_bucket.app : key => bucket.url }
}
