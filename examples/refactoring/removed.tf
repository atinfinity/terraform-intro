removed {
  from = google_storage_bucket_object.notes

  lifecycle {
    destroy = false # 実物は消さず、管理だけをやめる
  }
}
