# Test fixture: a service account created in the same apply as the bucket,
# so its email is unknown at plan time. Used by accepts_computed_member.

resource "google_service_account" "app" {
  project    = "test-project"
  account_id = "app-reader"
}

module "bucket" {
  source = "../../.."

  project_id = "test-project"
  name       = "test-bucket-123"
  location   = "asia-south1"

  iam_members = {
    app_reader = {
      role   = "roles/storage.objectViewer"
      member = "serviceAccount:${google_service_account.app.email}"
    }
  }
}
