terraform {
  required_version = ">= 1.0"

  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

variable "words" {
  description = "名前に使う単語の数"
  type        = number
  default     = 2
}

resource "random_pet" "name" {
  length = var.words
}

output "pet_name" {
  description = "決まった名前"
  value       = random_pet.name.id
}
