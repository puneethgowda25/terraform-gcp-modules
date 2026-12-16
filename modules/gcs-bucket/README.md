# gcs-bucket

Terraform module for a Google Cloud Storage bucket with secure defaults, plus optional additive IAM grants.

Out of the box the bucket is private and versioned:

- Public access prevention is `enforced`.
- Uniform bucket-level access is on (IAM only, no per-object ACLs).
- Object versioning is on.
- `force_destroy` is off, so Terraform will not delete a bucket that still holds objects.
- A `managed-by = terraform` label is added.

Settings that GCS rejects together are caught at plan time with a clear message, instead of failing during apply.

## Requirements

| Name | Version |
|------|---------|
| Terraform | >= 1.7 |
| hashicorp/google | >= 8.0, < 9.0 |

## Usage

```hcl
module "bucket" {
  source = "git::https://github.com/puneethgowda25/terraform-gcp-modules.git//modules/gcs-bucket?ref=gcs-bucket/v1.0.0"

  project_id = "my-project"
  name       = "my-project-app-data"
  location   = "ASIA-SOUTH1"

  labels = {
    env  = "prod"
    team = "platform"
  }

  iam_members = {
    readers = { role = "roles/storage.objectViewer", member = "group:readers@example.com" }
  }
}
```

Pin `ref` to a release tag.

### IAM grants

`iam_members` is a map. The keys are names you choose; they identify each grant in Terraform state. Because the keys are fixed in your code, a member can be a value that is only known after apply, such as a service account created in the same run:

```hcl
iam_members = {
  app_reader = {
    role   = "roles/storage.objectViewer"
    member = "serviceAccount:${google_service_account.app.email}"
  }
}
```

Renaming a key removes the grant and creates it again under the new name. A runnable example is in [examples/basic](examples/basic).

### Lifecycle rules

```hcl
lifecycle_rules = [
  {
    action    = { type = "SetStorageClass", storage_class = "NEARLINE" }
    condition = { age = 30 }
  },
  {
    action    = { type = "Delete" }
    condition = { num_newer_versions = 3, with_state = "ARCHIVED" }
  },
]
```

### Retention policy

A retention policy cannot be combined with versioning, so turn versioning off:

```hcl
versioning = false
retention_policy = {
  retention_period = 2592000 # 30 days, in seconds
}
```

> **Warning:** `is_locked = true` cannot be undone. Once locked, the policy cannot be shortened or removed, and the bucket cannot be deleted until every object has met the retention period.

### Customer-managed encryption (CMEK)

```hcl
kms_key_name = "projects/P/locations/asia-south1/keyRings/R/cryptoKeys/K"
```

The project's Cloud Storage service agent needs `roles/cloudkms.cryptoKeyEncrypterDecrypter` on the key before the bucket is created. This module does not grant it.

## Inputs

### Required

| Name | Type | Description |
|------|------|-------------|
| `project_id` | `string` | Project the bucket is created in. |
| `name` | `string` | Globally unique bucket name. 3-63 characters of lowercase letters, digits, `-`, `_` and `.`; must start and end with a letter or digit; must not contain `goog`. |
| `location` | `string` | Region (`ASIA-SOUTH1`), dual-region (`ASIA1`) or multi-region (`ASIA`). Upper-cased automatically. |

### Optional

| Name | Type | Default | Description |
|------|------|---------|-------------|
| `storage_class` | `string` | `"STANDARD"` | `STANDARD`, `NEARLINE`, `COLDLINE` or `ARCHIVE`. Must be `STANDARD` when `autoclass` is set. |
| `labels` | `map(string)` | `{}` | Bucket labels. `managed-by = terraform` is merged in. |
| `force_destroy` | `bool` | `false` | Allow deleting the bucket while it still holds objects. |
| `versioning` | `bool` | `true` | Object versioning. Must be `false` when `retention_policy` is set. |
| `uniform_bucket_level_access` | `bool` | `true` | IAM-only access control. |
| `public_access_prevention` | `string` | `"enforced"` | `enforced` or `inherited` (follow the org policy). |
| `soft_delete_retention_seconds` | `number` | `null` | `0` disables soft delete; otherwise 604800-7776000 (7-90 days). `null` keeps the GCS default of 7 days. |
| `retention_policy` | `object` | `null` | `{ retention_period = number, is_locked = optional(bool, false) }`. Period in seconds. |
| `kms_key_name` | `string` | `null` | Cloud KMS key ID for default CMEK encryption. |
| `default_event_based_hold` | `bool` | `false` | Place an event-based hold on every new object. |
| `lifecycle_rules` | `list(object)` | `[]` | Each rule has `action` (`type` is `Delete`, `SetStorageClass` or `AbortIncompleteMultipartUpload`; `storage_class` is required for `SetStorageClass`) and `condition` (any of the GCS lifecycle conditions). |
| `autoclass` | `object` | `null` | `{ terminal_storage_class = optional(string, "NEARLINE") }`. `NEARLINE` or `ARCHIVE`. Setting it enables autoclass. |
| `requester_pays` | `bool` | `false` | Bill requesters instead of the bucket owner. |
| `custom_placement_regions` | `list(string)` | `null` | Exactly two regions for a configurable dual-region bucket. `location` must be the matching multi-region. |
| `hierarchical_namespace` | `bool` | `false` | Real folders. Needs uniform bucket-level access. Can only be set at creation. |
| `cors` | `list(object)` | `[]` | `{ origin, method, response_header = [], max_age_seconds = 3600 }`. |
| `website` | `object` | `null` | `{ main_page_suffix, not_found_page }`. Public serving also needs `public_access_prevention = "inherited"` and an `allUsers` grant. |
| `logging` | `object` | `null` | `{ log_bucket, log_object_prefix }`. |
| `iam_members` | `map(object)` | `{}` | Grants keyed by a name you choose, each `{ role, member }`, created with `google_storage_bucket_iam_member`. Additive: grants made outside this module are kept. The same role and member under two keys is rejected. |

## Outputs

| Name | Description |
|------|-------------|
| `name` | Bucket name. |
| `id` | Bucket ID. |
| `url` | `gs://NAME` URL. |
| `self_link` | API URI. |
| `location` | Bucket location. |
| `bucket` | The full `google_storage_bucket` resource, for attributes not listed above. |

## Checks at plan time

Besides per-input validation, the plan fails if:

- `versioning` is on and `retention_policy` is set.
- `autoclass` is set and `storage_class` is not `STANDARD`.
- `hierarchical_namespace` is on and `uniform_bucket_level_access` is off.
- `iam_members` grants the same role to the same member under more than one key.

## Testing

The tests use a mock Google provider, so they need no GCP project or credentials.

```sh
cd modules/gcs-bucket
terraform init
terraform test
```
