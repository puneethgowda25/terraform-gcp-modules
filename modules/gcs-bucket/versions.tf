# versions.tf: the Terraform and provider versions this module works with.
# Ranges, not exact pins: the calling project's lock file picks the exact version.
# There is no provider block here on purpose: the caller configures the provider.

terraform {
  required_version = ">= 1.7"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 8.0, < 9.0"
    }
  }
}
