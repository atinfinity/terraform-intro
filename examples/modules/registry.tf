# ---- 公開モジュールを、バージョンを固定して呼び出す ----
module "archive" {
  source  = "terraform-google-modules/cloud-storage/google//modules/simple_bucket"
  version = "12.4.1"

  project_id               = var.project_id
  name                     = "${var.project_id}-tf-mod-archive"
  location                 = "US-CENTRAL1"
  public_access_prevention = "enforced"
}
