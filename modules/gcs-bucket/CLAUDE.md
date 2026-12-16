# gcs-bucket module

Terraform module for one Google Cloud Storage bucket plus additive IAM grants. User-facing docs are in README.md.

## Commands

Run from this folder:

```sh
terraform init          # once, or after changing versions.tf
terraform fmt -recursive
terraform validate
terraform test          # mock provider; no GCP credentials needed
```

All three of fmt, validate and test must pass before a change is done.

## Layout

- `versions.tf`: Terraform >= 1.7, google provider `>= 8.0, < 9.0`.
- `variables.tf`: inputs, grouped by section headers (Required, Core settings, Data protection, Lifecycle and cost, Placement and features, IAM).
- `main.tf`: `google_storage_bucket.this` and `google_storage_bucket_iam_member.this`. Optional blocks are `dynamic` blocks driven by `null` / empty-list inputs.
- `outputs.tf`: `name`, `id`, `url`, `self_link`, `location`, `bucket`.
- `examples/basic/`: minimal caller. It uses `source = "../.."`.
- `tests/gcs_bucket.tftest.hcl`: unit tests with `mock_provider "google" {}`.
- `tests/computed_member.tftest.hcl` + `tests/fixtures/computed_member/`: regression test that an IAM member unknown until apply still plans. Kept in its own file because a failing run skips every later run in the same file.

## Conventions

- **Secure by default.** Defaults stay private: `public_access_prevention = "enforced"`, uniform bucket-level access on, versioning on, `force_destroy = false`. Do not loosen a default; add an opt-in input instead.
- **Fail at plan, not apply.** Check a single input with a `validation` block in `variables.tf`. Check a combination of inputs that GCS rejects with a `precondition` in the bucket's `lifecycle` block in `main.tf`.
- **Optional features** are `null` (objects/strings) or `[]` (lists) by default and switch a `dynamic` block on. Use `optional()` with defaults inside object types.
- **IAM is additive only** (`google_storage_bucket_iam_member`). Do not switch to `_iam_binding` or `_iam_policy`: those remove grants made outside the module. `iam_members` is a map keyed by caller-chosen names, used directly as `for_each`. Never derive keys from `member` or other values that can be unknown at plan time: `for_each` keys must be known at plan.
- Every new input needs a `description`, and every new output needs one too.
- `labels` always gets `managed-by = terraform` merged in.

## When changing the module

- Add a test for each new validation (a `run` with `expect_failures = [var.<name>]`) and each new precondition (`expect_failures = [google_storage_bucket.this]`).
- Add an assertion to `full_configuration` or a new `run` when wiring a new input through to the resource.
- Update README.md: the inputs/outputs tables, and "Checks at plan time" for new preconditions.
- Keep the provider constraint in `examples/basic/main.tf` in step with `versions.tf`.

## Releases

Callers pin `?ref=gcs-bucket/vX.Y.Z` (tag per module, semver). Removing or renaming an input or output, or changing a default, is a major version bump.

## Do not commit

`.terraform/` (provider binaries) or any `*.tfstate` files. `.terraform.lock.hcl` in this folder only exists for local testing; modules usually do not commit it.
