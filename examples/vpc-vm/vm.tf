resource "google_compute_instance" "web" {
  name         = "tf-web"
  machine_type = "e2-micro"
  zone         = "${var.region}-a"
  tags         = ["tf-web"]

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
      size  = 10
      type  = "pd-standard"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.main.id
    access_config {} # 空のブロックで、外部IPを付ける
  }

  # テンプレートの ${message} に値を埋め込んで、起動スクリプトにする
  metadata_startup_script = templatefile("${path.module}/setup.sh.tftpl", {
    message = var.message
  })
}
