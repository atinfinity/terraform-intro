terraform {
  required_version = ">= 1.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
  }

  # 状態ファイルの置き場所。バケット名は init のときに渡す
  backend "gcs" {
    prefix = "environments/prod"
  }
}

variable "project_id" {
  description = "この環境のプロジェクトのID"
  type        = string
}

variable "versioning" {
  description = "上書きや削除をしても、前の版を残すか"
  type        = bool
}

provider "google" {
  project = var.project_id
  region  = "us-central1"
}

module "app" {
  source = "../../modules/app"

  env        = "prod"
  project_id = var.project_id
  versioning = var.versioning
}

output "bucket_url" {
  description = "作ったバケットのURL"
  value       = module.app.bucket_url
}
