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
  type        = list(string)
  default     = ["web", "batch", "db"]
}

# サーバーの代わりに、「役割-ランダムな単語」という名前を作る
resource "random_pet" "server" {
  count = length(var.servers)

  prefix = var.servers[count.index]
  length = 1
}

output "server_names" {
  description = "できた名前"
  value       = random_pet.server[*].id
}
