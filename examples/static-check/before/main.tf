terraform {
  required_version = ">= 1.0"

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

variable "zone" {
  description = "VMを置くゾーン"
  type        = string
  default     = "us-central1-a"
}

provider "google" {
  project = var.project_id
  region  = "us-central1"
}

# ---- VM ----
resource "google_compute_instance" "web" {
  name         = "web"
  machine_type = "e2-micr0"
  zone         = "us-central1-a"

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
    }
  }

  network_interface {
    network = "default"
  }
}

# ---- VMにSSHでつなぐための許可 ----
resource "google_compute_firewall" "ssh" {
  name    = "allow-ssh"
  network = "default"

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = ["0.0.0.0/0"]
}

# ---- 社内の資料を置くバケット ----
resource "google_storage_bucket" "docs" {
  name     = "${var.project_id}-docs"
  location = "US-CENTRAL1"

  uniform_bucket_level_access = true
}

resource "google_storage_bucket_iam_member" "docs" {
  bucket = google_storage_bucket.docs.name
  role   = "roles/storage.objectViewer"
  member = "allUsers"
}
