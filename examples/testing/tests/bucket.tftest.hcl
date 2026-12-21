# Google Cloudの代役を使う。認証も接続もしない
mock_provider "google" {}

# すべてのテストに渡す変数
variables {
  project_id = "my-project"
}

run "dev_bucket" {
  command = plan

  assert {
    condition     = google_storage_bucket.app.name == "my-project-dev-app"
    error_message = "バケット名に、プロジェクトIDと環境の名前が入っていません。"
  }

  assert {
    condition     = google_storage_bucket.app.public_access_prevention == "enforced"
    error_message = "バケットを公開できる設定になっています。"
  }
}

run "prod_keeps_old_versions" {
  command = plan

  variables {
    env = "prod"
  }

  assert {
    condition     = google_storage_bucket.app.versioning[0].enabled
    error_message = "本番なのに、バージョニングが無効です。"
  }
}

run "reject_unknown_env" {
  command = plan

  variables {
    env = "stg"
  }

  # var.env の検査で止まれば、テストは成功
  expect_failures = [var.env]
}
