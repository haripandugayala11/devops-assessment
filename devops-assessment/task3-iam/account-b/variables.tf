variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "account_a_id" {
  type    = string
  default = "000000000000"
}

variable "account_b_id" {
  type    = string
  default = "111111111111"
}

variable "bucket_name" {
  description = "The single bucket roleC gets full access to."
  type        = string
  default     = "account-b-shared-data-change-me"
}
