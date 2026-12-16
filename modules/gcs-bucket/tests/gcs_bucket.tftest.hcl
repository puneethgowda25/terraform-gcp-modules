# Unit tests. They use a mock provider: no GCP project or credentials needed.
# Run from the module folder:  terraform init && terraform test

mock_provider "google" {}

variables {
  project_id = "test-project"
  name       = "test-bucket-123"
  location   = "asia-south1"
}

run "secure_defaults" {
  command = plan

  assert {
    condition     = google_storage_bucket.this.location == "ASIA-SOUTH1"
    error_message = "location should be upper-cased."
  }

  assert {
    condition     = google_storage_bucket.this.uniform_bucket_level_access == true
    error_message = "Uniform bucket-level access should be on by default."
  }

  assert {
    condition     = google_storage_bucket.this.public_access_prevention == "enforced"
    error_message = "Public access prevention should be enforced by default."
  }

  assert {
    condition     = google_storage_bucket.this.versioning[0].enabled == true
    error_message = "Versioning should be on by default."
  }

  assert {
    condition     = google_storage_bucket.this.force_destroy == false
    error_message = "force_destroy should be off by default."
  }

  assert {
    condition     = google_storage_bucket.this.labels["managed-by"] == "terraform"
    error_message = "managed-by label should be added."
  }

  assert {
    condition     = length(google_storage_bucket_iam_member.this) == 0
    error_message = "No IAM grants should be created by default."
  }
}

run "full_configuration" {
  command = plan

  variables {
    labels       = { env = "prod", team = "data" }
    versioning   = false
    kms_key_name = "projects/p/locations/asia-south1/keyRings/r/cryptoKeys/k"
    retention_policy = {
      retention_period = 86400
    }
    lifecycle_rules = [
      {
        action    = { type = "SetStorageClass", storage_class = "NEARLINE" }
        condition = { age = 30 }
      },
      {
        action    = { type = "Delete" }
        condition = { age = 365, with_state = "ANY" }
      },
    ]
    iam_members = {
      readers   = { role = "roles/storage.objectViewer", member = "group:readers@example.com" }
      app_admin = { role = "roles/storage.objectAdmin", member = "serviceAccount:app@test-project.iam.gserviceaccount.com" }
    }
  }

  assert {
    condition     = google_storage_bucket.this.labels["env"] == "prod" && google_storage_bucket.this.labels["managed-by"] == "terraform"
    error_message = "User labels should be merged with the managed-by label."
  }

  assert {
    condition     = google_storage_bucket.this.encryption[0].default_kms_key_name == "projects/p/locations/asia-south1/keyRings/r/cryptoKeys/k"
    error_message = "CMEK key should be set."
  }

  assert {
    condition     = tostring(google_storage_bucket.this.retention_policy[0].retention_period) == "86400"
    error_message = "Retention policy should be set."
  }

  assert {
    condition     = length(google_storage_bucket.this.lifecycle_rule) == 2
    error_message = "Two lifecycle rules should be created."
  }

  assert {
    condition     = length(google_storage_bucket_iam_member.this) == 2
    error_message = "Two IAM grants should be created."
  }

  assert {
    condition     = google_storage_bucket_iam_member.this["readers"].member == "group:readers@example.com"
    error_message = "IAM grants should be keyed by the caller's names."
  }
}

run "apply_outputs" {
  command = apply

  assert {
    condition     = output.name == "test-bucket-123"
    error_message = "name output should match the input."
  }
}

# ---- Input validation: each run must FAIL on the named input ----

run "rejects_bad_name" {
  command = plan
  variables { name = "Bad_Name!" }
  expect_failures = [var.name]
}

run "rejects_goog_in_name" {
  command = plan
  variables { name = "my-google-bucket" }
  expect_failures = [var.name]
}

run "rejects_bad_storage_class" {
  command = plan
  variables { storage_class = "SUPERFAST" }
  expect_failures = [var.storage_class]
}

run "rejects_bad_label" {
  command = plan
  variables { labels = { Env = "Prod" } }
  expect_failures = [var.labels]
}

run "rejects_set_storage_class_without_class" {
  command = plan
  variables {
    lifecycle_rules = [{
      action    = { type = "SetStorageClass" }
      condition = { age = 30 }
    }]
  }
  expect_failures = [var.lifecycle_rules]
}

run "rejects_bad_soft_delete" {
  command = plan
  variables { soft_delete_retention_seconds = 3600 }
  expect_failures = [var.soft_delete_retention_seconds]
}

run "rejects_bad_iam_member" {
  command = plan
  variables {
    iam_members = {
      bad = { role = "roles/storage.objectViewer", member = "someone@example.com" }
    }
  }
  expect_failures = [var.iam_members]
}

run "rejects_duplicate_iam_grant" {
  command = plan
  variables {
    iam_members = {
      readers       = { role = "roles/storage.objectViewer", member = "group:readers@example.com" }
      readers_again = { role = "roles/storage.objectViewer", member = "group:readers@example.com" }
    }
  }
  expect_failures = [var.iam_members]
}

# ---- Preconditions: invalid combinations GCS would reject ----

run "rejects_versioning_with_retention" {
  command = plan
  variables {
    retention_policy = { retention_period = 86400 }
  }
  expect_failures = [google_storage_bucket.this]
}

run "rejects_autoclass_with_non_standard_class" {
  command = plan
  variables {
    autoclass     = {}
    storage_class = "NEARLINE"
  }
  expect_failures = [google_storage_bucket.this]
}
