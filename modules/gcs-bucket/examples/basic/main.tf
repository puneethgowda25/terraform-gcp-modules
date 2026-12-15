# Minimal usage: a private, versioned bucket with secure defaults.
#
# In your own repo, point `source` at a tagged release instead of the local path:
#   source = "git::https://github.com/puneethgowda25/terraform-gcp-modules.git//modules/gcs-bucket?ref=gcs-bucket/v1.0.0"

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
  description = "GCP project to create the bucket in."
  type        = string
}

module "bucket" {
  source = "../.."

  project_id = var.project_id
  name       = "${var.project_id}-basic-example"
  location   = "ASIA-SOUTH1"

  labels = {
    env  = "dev"
    team = "platform"
  }
}

output "bucket_url" {
  value = module.bucket.url
}
