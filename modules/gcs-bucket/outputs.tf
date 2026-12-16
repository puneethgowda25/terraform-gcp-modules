# outputs.tf: values returned to the caller, e.g. module.bucket.url.

output "name" {
  description = "Bucket name."
  value       = google_storage_bucket.this.name
}

output "id" {
  description = "Bucket ID."
  value       = google_storage_bucket.this.id
}

output "url" {
  description = "Bucket URL (gs://NAME)."
  value       = google_storage_bucket.this.url
}

output "self_link" {
  description = "Bucket self link (API URI)."
  value       = google_storage_bucket.this.self_link
}

output "location" {
  description = "Bucket location."
  value       = google_storage_bucket.this.location
}

output "bucket" {
  description = "The full bucket resource, for attributes not exposed above."
  value       = google_storage_bucket.this
}
