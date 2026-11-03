variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "account_a_id" {
  type    = string
  default = "000000000000"
}

variable "ci_user_name" {
  description = "The ci IAM user created in task3-iam/account-a."
  type        = string
  default     = "ci"
}

variable "ecr_repository" {
  type    = string
  default = "my-app"
}

variable "ecs_cluster" {
  type    = string
  default = "my-cluster"
}

variable "ecs_service" {
  type    = string
  default = "my-app-service"
}

variable "task_execution_role" {
  description = "Name of the ECS task execution role referenced by the task definition."
  type        = string
  default     = "ecsTaskExecutionRole"
}

variable "task_role" {
  description = "Name of the ECS task role referenced by the task definition."
  type        = string
  default     = "my-app-task-role"
}

variable "artifact_bucket" {
  description = "Build artifacts bucket (read only for ci)."
  type        = string
  default     = "my-build-artifacts"
}
