variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "account_a_id" {
  description = "Account A (users, groups, roleA, roleB)."
  type        = string
  default     = "000000000000"
}

variable "account_b_id" {
  description = "Account B (roleC and the bucket)."
  type        = string
  default     = "111111111111"
}

variable "console_users" {
  description = "The two users for group2 (console + CLI)."
  type        = list(string)
  default     = ["alice.smith", "bob.jones"]
}

variable "pgp_key" {
  description = "Optional base64 PGP public key used to encrypt the generated console passwords in state. Strongly recommended."
  type        = string
  default     = null
}
