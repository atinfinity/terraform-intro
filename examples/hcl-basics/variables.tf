variable "project_id" {
  description = "リソースを作るプロジェクトのID"
  type        = string
}

variable "region" {
  description = "リソースを作るリージョン"
  type        = string
  default     = "us-central1"
}

variable "env" {
  description = "環境の名前"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "prod"], var.env)
    error_message = "env には dev か prod を指定してください。"
  }
}

variable "bucket_names" {
  description = "作るバケットの用途"
  type        = set(string)
  default     = ["images", "logs"]
}
