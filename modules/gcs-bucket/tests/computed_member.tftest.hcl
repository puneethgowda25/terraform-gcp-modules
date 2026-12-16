# Regression test: IAM members that are only known after apply.
# Uses a mock provider: no GCP project or credentials needed.

mock_provider "google" {}

# A service account created in the same apply has no email at plan time.
# Keys chosen by the caller keep for_each working anyway.
run "accepts_computed_member" {
  command = plan

  module {
    source = "./tests/fixtures/computed_member"
  }

  assert {
    condition     = module.bucket.name == "test-bucket-123"
    error_message = "Plan should succeed when an IAM member is only known after apply."
  }
}
