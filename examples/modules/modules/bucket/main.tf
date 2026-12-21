resource "google_storage_bucket" "this" {
  name     = var.name
  location = var.location

  # 公開を防ぐ設定は、呼び出す側から変えられないようにする
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  versioning {
    enabled = var.versioning
  }
}
