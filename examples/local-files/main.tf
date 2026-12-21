# ---- Terraform本体とプロバイダのバージョン ----
terraform {
  required_version = ">= 1.0"

  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

# ---- 入力：あいさつの言葉は変数で受け取る ----
variable "greeting" {
  description = "ファイルに書くあいさつ"
  type        = string
  default     = "Hello"
}

# ---- リソース1：ランダムな名前 ----
resource "random_pet" "name" {
  length = 2 # 単語の数
}

# ---- リソース2：手元に置くファイル ----
resource "local_file" "hello" {
  filename = "${path.module}/hello.txt"
  content  = "${var.greeting}, ${random_pet.name.id}!\n"
}

# ---- 出力：作ったあとに知りたい値 ----
output "pet_name" {
  description = "決まった名前"
  value       = random_pet.name.id
}
