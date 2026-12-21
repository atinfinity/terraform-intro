terraform {
  required_version = ">= 1.1" # moved ブロックに必要

  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

variable "servers" {
  description = "サーバーの役割"
  type        = set(string)
  default     = ["web", "batch", "db"]
}

# サーバーの代わりに、「役割-ランダムな単語」という名前を作る
resource "random_pet" "server" {
  for_each = var.servers

  prefix = each.key
  length = 1
}

output "server_names" {
  description = "できた名前"
  value       = { for role, pet in random_pet.server : role => pet.id }
}
