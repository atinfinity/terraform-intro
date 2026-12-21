terraform {
  required_version = ">= 1.7" # テストの mock_provider に必要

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
  default     = "dev"

  validation {
    condition     = contains(["dev", "prod"], var.env)
    error_message = "env には dev か prod を指定してください。"
  }
}

provider "google" {
  project = var.project_id
  region  = "us-central1"
}

resource "google_storage_bucket" "app" {
  name     = "${var.project_id}-${var.env}-app"
  location = "US-CENTRAL1"

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  versioning {
    enabled = var.env == "prod" # 本番だけ、前の版を残す
  }
}
