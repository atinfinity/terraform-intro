terraform {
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

variable "env" {
  description = "環境の名前"
  type        = string
}

variable "versioning" {
  description = "上書きや削除をしても、前の版を残すか"
  type        = bool
}

resource "google_storage_bucket" "app" {
  name     = "${var.project_id}-${var.env}-app" # 環境の名前を入れて、重ならないようにする
  location = "US-CENTRAL1"
  labels   = { env = var.env }

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  versioning {
    enabled = var.versioning
  }
}

output "bucket_url" {
  description = "作ったバケットのURL"
  value       = google_storage_bucket.app.url
}
