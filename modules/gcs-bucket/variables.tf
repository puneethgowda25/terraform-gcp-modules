# variables.tf: the module's inputs.
# Only project_id, name and location are required. Every other input has a
# secure default, and validation blocks reject bad values at plan time.

###############################################################################
# Required
###############################################################################

variable "project_id" {
  description = "ID of the GCP project the bucket is created in."
  type        = string
}

variable "name" {
  description = "Globally unique bucket name. 3-63 chars: lowercase letters, digits, '-', '_' and '.'; must start and end with a letter or digit; must not contain 'goog'."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9._-]{1,61}[a-z0-9]$", var.name))
    error_message = "name must be 3-63 characters of lowercase letters, digits, '-', '_' or '.', and start and end with a letter or digit."
  }

  validation {
    condition     = !strcontains(var.name, "goog")
    error_message = "name must not contain \"goog\"."
  }
}

variable "location" {
  description = "Bucket location: a region (e.g. ASIA-SOUTH1), dual-region (e.g. ASIA1) or multi-region (e.g. ASIA). Upper-cased automatically."
  type        = string
}

###############################################################################
# Core settings (secure defaults)
###############################################################################

variable "storage_class" {
  description = "Default storage class for new objects. Must be STANDARD when autoclass is enabled."
  type        = string
  default     = "STANDARD"

  validation {
    condition     = contains(["STANDARD", "NEARLINE", "COLDLINE", "ARCHIVE"], var.storage_class)
    error_message = "storage_class must be one of STANDARD, NEARLINE, COLDLINE, ARCHIVE."
  }
}

variable "labels" {
  description = "Labels applied to the bucket. A 'managed-by = terraform' label is added automatically."
  type        = map(string)
  default     = {}

  validation {
    condition = alltrue([
      for k, v in var.labels :
      can(regex("^[a-z][a-z0-9_-]{0,62}$", k)) && can(regex("^[a-z0-9_-]{0,63}$", v))
    ])
    error_message = "Label keys must start with a lowercase letter; keys and values may only contain lowercase letters, digits, '_' and '-' (max 63 chars)."
  }
}

variable "force_destroy" {
  description = "Allow Terraform to delete the bucket even if it still contains objects. Keep false in production."
  type        = bool
  default     = false
}

variable "versioning" {
  description = "Enable object versioning. Cannot be combined with retention_policy."
  type        = bool
  default     = true
}

variable "uniform_bucket_level_access" {
  description = "Use IAM only (no per-object ACLs). Strongly recommended."
  type        = bool
  default     = true
}

variable "public_access_prevention" {
  description = "'enforced' blocks all public access; 'inherited' follows the org policy."
  type        = string
  default     = "enforced"

  validation {
    condition     = contains(["enforced", "inherited"], var.public_access_prevention)
    error_message = "public_access_prevention must be \"enforced\" or \"inherited\"."
  }
}

variable "soft_delete_retention_seconds" {
  description = "How long deleted objects stay recoverable. 0 disables soft delete; otherwise 604800 (7 days) to 7776000 (90 days). null keeps the GCS default (7 days)."
  type        = number
  default     = null

  validation {
    condition = (
      var.soft_delete_retention_seconds == null ? true :
      var.soft_delete_retention_seconds == 0 || (var.soft_delete_retention_seconds >= 604800 && var.soft_delete_retention_seconds <= 7776000)
    )
    error_message = "soft_delete_retention_seconds must be 0 or between 604800 and 7776000."
  }
}

###############################################################################
# Data protection
###############################################################################

variable "retention_policy" {
  description = "Minimum time objects must be kept. WARNING: is_locked = true is irreversible and the bucket cannot be deleted until every object has met the retention period."
  type = object({
    retention_period = number # seconds
    is_locked        = optional(bool, false)
  })
  default = null

  validation {
    condition     = var.retention_policy == null ? true : var.retention_policy.retention_period > 0
    error_message = "retention_policy.retention_period must be greater than 0."
  }
}

variable "kms_key_name" {
  description = "Full ID of a Cloud KMS key for default CMEK encryption (projects/P/locations/L/keyRings/R/cryptoKeys/K). The project's GCS service agent needs roles/cloudkms.cryptoKeyEncrypterDecrypter on it."
  type        = string
  default     = null
}

variable "default_event_based_hold" {
  description = "Place an event-based hold on every new object."
  type        = bool
  default     = false
}

###############################################################################
# Lifecycle and cost
###############################################################################

variable "lifecycle_rules" {
  description = "Object lifecycle rules. action.type is Delete, SetStorageClass or AbortIncompleteMultipartUpload."
  type = list(object({
    action = object({
      type          = string
      storage_class = optional(string)
    })
    condition = object({
      age                        = optional(number)
      created_before             = optional(string) # YYYY-MM-DD
      with_state                 = optional(string) # LIVE, ARCHIVED or ANY
      matches_storage_class      = optional(list(string))
      matches_prefix             = optional(list(string))
      matches_suffix             = optional(list(string))
      num_newer_versions         = optional(number)
      days_since_noncurrent_time = optional(number)
      noncurrent_time_before     = optional(string) # YYYY-MM-DD
      days_since_custom_time     = optional(number)
      custom_time_before         = optional(string) # YYYY-MM-DD
    })
  }))
  default = []

  validation {
    condition = alltrue([
      for r in var.lifecycle_rules :
      contains(["Delete", "SetStorageClass", "AbortIncompleteMultipartUpload"], r.action.type)
    ])
    error_message = "lifecycle_rules[*].action.type must be Delete, SetStorageClass or AbortIncompleteMultipartUpload."
  }

  validation {
    condition = alltrue([
      for r in var.lifecycle_rules :
      r.action.type != "SetStorageClass" || r.action.storage_class != null
    ])
    error_message = "lifecycle_rules with action.type SetStorageClass must set action.storage_class."
  }

  validation {
    condition = alltrue([
      for r in var.lifecycle_rules :
      r.condition.with_state == null || contains(["LIVE", "ARCHIVED", "ANY"], coalesce(r.condition.with_state, "ANY"))
    ])
    error_message = "lifecycle_rules[*].condition.with_state must be LIVE, ARCHIVED or ANY."
  }
}

variable "autoclass" {
  description = "Let GCS move objects between storage classes automatically. terminal_storage_class is NEARLINE (default) or ARCHIVE."
  type = object({
    terminal_storage_class = optional(string, "NEARLINE")
  })
  default = null

  validation {
    condition     = var.autoclass == null ? true : contains(["NEARLINE", "ARCHIVE"], var.autoclass.terminal_storage_class)
    error_message = "autoclass.terminal_storage_class must be NEARLINE or ARCHIVE."
  }
}

variable "requester_pays" {
  description = "Charge requesters (not the bucket owner) for access."
  type        = bool
  default     = false
}

###############################################################################
# Placement and features
###############################################################################

variable "custom_placement_regions" {
  description = "Exactly two regions for a configurable dual-region bucket (e.g. [\"ASIA-SOUTH1\", \"ASIA-SOUTH2\"]). location must then be the matching multi-region (e.g. ASIA)."
  type        = list(string)
  default     = null

  validation {
    condition     = var.custom_placement_regions == null ? true : length(var.custom_placement_regions) == 2
    error_message = "custom_placement_regions must contain exactly two regions."
  }
}

variable "hierarchical_namespace" {
  description = "Enable hierarchical namespace (real folders). Requires uniform_bucket_level_access. Can only be set at creation."
  type        = bool
  default     = false
}

variable "cors" {
  description = "CORS rules for browser access."
  type = list(object({
    origin          = list(string)
    method          = list(string)
    response_header = optional(list(string), [])
    max_age_seconds = optional(number, 3600)
  }))
  default = []
}

variable "website" {
  description = "Static website settings. Serving publicly also requires public_access_prevention = \"inherited\" and an allUsers IAM grant."
  type = object({
    main_page_suffix = optional(string)
    not_found_page   = optional(string)
  })
  default = null
}

variable "logging" {
  description = "Write usage and storage logs to another bucket."
  type = object({
    log_bucket        = string
    log_object_prefix = optional(string)
  })
  default = null
}

###############################################################################
# IAM
###############################################################################

variable "iam_members" {
  description = "Additive IAM grants on the bucket, keyed by a name you choose (e.g. app_reader). Each entry grants one role to one member (e.g. \"serviceAccount:app@p.iam.gserviceaccount.com\"). Keys must be known at plan time; members may be computed (e.g. a service account created in the same apply). Existing grants made outside this module are left alone."
  type = map(object({
    role   = string
    member = string
  }))
  default = {}

  validation {
    condition = alltrue([
      for m in values(var.iam_members) :
      can(regex("^(user|serviceAccount|group|domain|principal|principalSet|projectOwner|projectEditor|projectViewer):.+$|^(allUsers|allAuthenticatedUsers)$", m.member))
    ])
    error_message = "Each iam_members[*].member must be a valid IAM principal such as user:x@y.com, serviceAccount:..., group:..., domain:..., or allUsers."
  }

  # Two keys granting the same role to the same member would create two
  # resources managing one grant: removing either one revokes the access.
  validation {
    condition = (
      length(distinct([for m in values(var.iam_members) : "${m.role} ${m.member}"])) == length(var.iam_members)
    )
    error_message = "iam_members contains the same role and member under more than one key."
  }
}
