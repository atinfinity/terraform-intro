variable "env" {
  description = "環境の名前"
  type        = string
  default     = "dev"
}

variable "servers" {
  description = "サーバーの役割と台数"
  type        = map(number)
  default = {
    web   = 2
    batch = 1
    db    = 1
  }
}

locals {
  zones  = ["us-central1-a", "us-central1-b", "us-central1-c"]
  prefix = "my-app-${var.env}"
}
