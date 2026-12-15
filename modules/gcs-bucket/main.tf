locals {
  labels = merge(var.labels, { "managed-by" = "terraform" })

  # Static keys so for_each works even when member emails are computed later.
  iam_members = { for m in var.iam_members : "${m.role} ${m.member}" => m }
}

resource "google_storage_bucket" "this" {
  project       = var.project_id
  name          = var.name
  location      = upper(var.location)
  storage_class = var.storage_class
  labels        = local.labels
  force_destroy = var.force_destroy

  uniform_bucket_level_access = var.uniform_bucket_level_access
  public_access_prevention    = var.public_access_prevention
  default_event_based_hold    = var.default_event_based_hold
  requester_pays              = var.requester_pays

  versioning {
    enabled = var.versioning
  }

  dynamic "soft_delete_policy" {
    for_each = var.soft_delete_retention_seconds == null ? [] : [var.soft_delete_retention_seconds]
    content {
      retention_duration_seconds = soft_delete_policy.value
    }
  }

  dynamic "retention_policy" {
    for_each = var.retention_policy == null ? [] : [var.retention_policy]
    content {
      retention_period = retention_policy.value.retention_period
      is_locked        = retention_policy.value.is_locked
    }
  }

  dynamic "encryption" {
    for_each = var.kms_key_name == null ? [] : [var.kms_key_name]
    content {
      default_kms_key_name = encryption.value
    }
  }

  dynamic "lifecycle_rule" {
    for_each = var.lifecycle_rules
    content {
      action {
        type          = lifecycle_rule.value.action.type
        storage_class = lifecycle_rule.value.action.storage_class
      }
      condition {
        age                        = lifecycle_rule.value.condition.age
        created_before             = lifecycle_rule.value.condition.created_before
        with_state                 = lifecycle_rule.value.condition.with_state
        matches_storage_class      = lifecycle_rule.value.condition.matches_storage_class
        matches_prefix             = lifecycle_rule.value.condition.matches_prefix
        matches_suffix             = lifecycle_rule.value.condition.matches_suffix
        num_newer_versions         = lifecycle_rule.value.condition.num_newer_versions
        days_since_noncurrent_time = lifecycle_rule.value.condition.days_since_noncurrent_time
        noncurrent_time_before     = lifecycle_rule.value.condition.noncurrent_time_before
        days_since_custom_time     = lifecycle_rule.value.condition.days_since_custom_time
        custom_time_before         = lifecycle_rule.value.condition.custom_time_before
      }
    }
  }

  dynamic "autoclass" {
    for_each = var.autoclass == null ? [] : [var.autoclass]
    content {
      enabled                = true
      terminal_storage_class = autoclass.value.terminal_storage_class
    }
  }

  dynamic "custom_placement_config" {
    for_each = var.custom_placement_regions == null ? [] : [var.custom_placement_regions]
    content {
      data_locations = [for r in custom_placement_config.value : upper(r)]
    }
  }

  dynamic "hierarchical_namespace" {
    for_each = var.hierarchical_namespace ? [true] : []
    content {
      enabled = true
    }
  }

  dynamic "cors" {
    for_each = var.cors
    content {
      origin          = cors.value.origin
      method          = cors.value.method
      response_header = cors.value.response_header
      max_age_seconds = cors.value.max_age_seconds
    }
  }

  dynamic "website" {
    for_each = var.website == null ? [] : [var.website]
    content {
      main_page_suffix = website.value.main_page_suffix
      not_found_page   = website.value.not_found_page
    }
  }

  dynamic "logging" {
    for_each = var.logging == null ? [] : [var.logging]
    content {
      log_bucket        = logging.value.log_bucket
      log_object_prefix = logging.value.log_object_prefix
    }
  }

  lifecycle {
    # Combinations GCS rejects: fail at plan time with a clear message
    # instead of a vague API error during apply.
    precondition {
      condition     = !(var.versioning && var.retention_policy != null)
      error_message = "Object versioning and a retention policy cannot both be enabled. Set versioning = false when using retention_policy."
    }

    precondition {
      condition     = var.autoclass == null || var.storage_class == "STANDARD"
      error_message = "When autoclass is enabled, storage_class must be STANDARD."
    }

    precondition {
      condition     = !var.hierarchical_namespace || var.uniform_bucket_level_access
      error_message = "hierarchical_namespace requires uniform_bucket_level_access = true."
    }

    precondition {
      condition     = length(var.iam_members) == length(local.iam_members)
      error_message = "iam_members contains duplicate role/member pairs."
    }
  }
}

resource "google_storage_bucket_iam_member" "this" {
  for_each = local.iam_members

  bucket = google_storage_bucket.this.name
  role   = each.value.role
  member = each.value.member
}
