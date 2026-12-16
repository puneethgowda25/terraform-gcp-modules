# Several buckets from one module block, using for_each on the module.
#
# Each map key becomes part of the bucket name and the module's address in
# state (module.buckets["raw"], module.buckets["processed"], ...), so adding
# or removing one bucket never touches the others.
#
# Run:
#   terraform init
#   terraform plan  -var project_id=YOUR_PROJECT
#   terraform apply -var project_id=YOUR_PROJECT
#   terraform destroy -var project_id=YOUR_PROJECT

terraform {
  required_version = ">= 1.7"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 8.0, < 9.0"
    }
  }
}

provider "google" {
  project = var.project_id
}

variable "project_id" {
  description = "GCP project to create the buckets in."
  type        = string
}

locals {
  # One entry per bucket. Only the settings that differ are listed;
  # everything else uses the module's secure defaults.
  buckets = {
    raw = {
      storage_class   = "STANDARD"
      lifecycle_rules = []
    }
    processed = {
      storage_class = "STANDARD"
      lifecycle_rules = [{
        action    = { type = "SetStorageClass", storage_class = "NEARLINE" }
        condition = { age = 30 }
      }]
    }
    archive = {
      storage_class   = "ARCHIVE"
      lifecycle_rules = []
    }
  }
}

module "buckets" {
  source   = "../.."
  for_each = local.buckets

  project_id = var.project_id
  name       = "${var.project_id}-${each.key}" # bucket names are global: prefix with the project
  location   = "ASIA-SOUTH1"

  storage_class   = each.value.storage_class
  lifecycle_rules = each.value.lifecycle_rules

  # Testing only: lets `terraform destroy` delete buckets that still hold
  # objects. Leave this false (the default) for real data.
  force_destroy = true

  labels = {
    env     = "test"
    dataset = each.key
  }
}

output "bucket_urls" {
  description = "gs:// URL of each bucket, by key."
  value       = { for k, b in module.buckets : k => b.url }
}
