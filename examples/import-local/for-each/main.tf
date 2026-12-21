terraform {
  required_version = ">= 1.7" # import ブロックの for_each に必要

  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

locals {
  # 取り込むポート番号の一覧
  ports = {
    web = { result = 8081, min = 8000, max = 8999 }
    api = { result = 9090, min = 9000, max = 9999 }
  }
}

import {
  for_each = local.ports
  to       = random_integer.port[each.key]
  id       = "${each.value.result},${each.value.min},${each.value.max}"
}

resource "random_integer" "port" {
  for_each = local.ports
  min      = each.value.min
  max      = each.value.max
}
