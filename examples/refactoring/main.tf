terraform {
  required_version = ">= 1.7" # removed ブロックに必要

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
  }
}

variable "project_id" {
  description = "リソースを作るプロジェクトのID"
  type        = string
}

provider "google" {
  project = var.project_id
  region  = "us-central1"
}

resource "google_storage_bucket" "docs" {
  name     = "${var.project_id}-tf-import"
  location = "US-CENTRAL1"

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  labels = {
    owner = "docs-team"
  }

  lifecycle {
    prevent_destroy = true # 片付けるときは、この行を消す
    ignore_changes  = [labels]
  }
}

resource "google_storage_bucket_object" "guide" {
  name    = "guide.txt"
  bucket  = google_storage_bucket.docs.name
  content = "使い方のメモ"
}
