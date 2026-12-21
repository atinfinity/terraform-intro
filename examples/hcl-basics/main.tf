locals {
  prefix = "${var.project_id}-${var.env}"

  labels = {
    env        = var.env
    managed_by = "terraform"
  }
}

resource "google_storage_bucket" "app" {
  for_each = var.bucket_names

  name     = "${local.prefix}-${each.key}"
  location = var.region
  labels   = local.labels

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  versioning {
    enabled = var.env == "prod"
  }
}
