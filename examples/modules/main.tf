terraform {
  required_version = ">= 1.3"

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

# ---- 自作モジュールを2回呼び出す ----
module "images" {
  source = "./modules/bucket"

  name       = "${var.project_id}-tf-mod-images"
  versioning = true
}

module "logs" {
  source = "./modules/bucket"

  name = "${var.project_id}-tf-mod-logs"
}

# ---- モジュールの出力を、画面に出す ----
output "bucket_urls" {
  description = "用途ごとのバケットのURL"
  value = {
    images = module.images.url
    logs   = module.logs.url
  }
}
