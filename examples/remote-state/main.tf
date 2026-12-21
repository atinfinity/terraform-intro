# ---- Terraform本体とプロバイダのバージョン ----
terraform {
  required_version = ">= 1.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0" # 8.x の最新を使い、9.0 には上げない
    }
  }

  # ---- 状態ファイルの置き場所。バケット名は init のときに渡す ----
  backend "gcs" {
    prefix = "first-bucket"
  }
}

# ---- 入力：プロジェクトIDは変数で受け取る ----
variable "project_id" {
  description = "リソースを作るプロジェクトのID"
  type        = string
}

# ---- どのプロジェクト・リージョンを操作するか ----
provider "google" {
  project = var.project_id
  region  = "us-central1"
}

# ---- リソース1：バケット ----
resource "google_storage_bucket" "first" {
  name     = "${var.project_id}-tf-first" # バケット名は世界で一意にする
  location = "US-CENTRAL1"

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
}

# ---- リソース2：バケットに置くファイル ----
resource "google_storage_bucket_object" "hello" {
  name   = "hello.txt"
  bucket = google_storage_bucket.first.name
  source = "${path.module}/hello.txt"
}

# ---- 出力：作ったあとに知りたい値 ----
output "bucket_url" {
  description = "作ったバケットのURL"
  value       = google_storage_bucket.first.url
}
