variable "project_id" {
  description = "リソースを作るプロジェクトのID"
  type        = string
}

variable "region" {
  description = "サブネットとVMを作るリージョン"
  type        = string
  default     = "us-central1"
}

variable "message" {
  description = "Webページに表示する文"
  type        = string
  default     = "Hello, Terraform!"
}
