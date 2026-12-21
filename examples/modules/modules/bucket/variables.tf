variable "name" {
  description = "バケットの名前（世界で一意）"
  type        = string
}

variable "location" {
  description = "バケットを作る場所"
  type        = string
  default     = "US-CENTRAL1"
}

variable "versioning" {
  description = "上書きや削除の前の版を残すか"
  type        = bool
  default     = false
}
