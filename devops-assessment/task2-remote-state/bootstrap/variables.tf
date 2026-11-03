variable "region" {
  description = "AWS region for the state bucket and lock table."
  type        = string
  default     = "ap-south-1"
}

variable "state_bucket_name" {
  description = "Globally unique name for the S3 state bucket."
  type        = string
  default     = "devops-assessment-tfstate-change-me"
}

variable "lock_table_name" {
  description = "DynamoDB table used for state locking."
  type        = string
  default     = "terraform-state-locks"
}
