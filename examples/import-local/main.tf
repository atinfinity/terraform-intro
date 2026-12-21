terraform {
  required_version = ">= 1.5" # import ブロックに必要

  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

# 前から使っている名前の末尾（取り込んだもの）
resource "random_string" "suffix" {
  length = 6
}

# 前から使っているポート番号（取り込んだもの）
resource "random_integer" "port" {
  min = 8000
  max = 8999
}
