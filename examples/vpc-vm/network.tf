# VPCネットワーク。サブネットは自動で作らず、下で自分で作る
resource "google_compute_network" "main" {
  name                    = "tf-net"
  auto_create_subnetworks = false
}

# サブネット。上のネットワークの中に作る
resource "google_compute_subnetwork" "main" {
  name          = "tf-subnet"
  region        = var.region
  network       = google_compute_network.main.id
  ip_cidr_range = "10.0.1.0/24"
}

# HTTP（80番ポート）だけを、tf-web タグの付いたVMに通す
resource "google_compute_firewall" "http" {
  name          = "tf-allow-http"
  network       = google_compute_network.main.id
  direction     = "INGRESS"
  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["tf-web"]

  allow {
    protocol = "tcp"
    ports    = ["80"]
  }
}
