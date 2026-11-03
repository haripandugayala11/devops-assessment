variable "region" {
  description = "AWS region."
  type        = string
  default     = "ap-south-1"
}

variable "environment" {
  description = "Value for the Environment tag."
  type        = string
  default     = "dev"
}

variable "owner" {
  description = "Value for the Owner tag."
  type        = string
}

variable "subnet_id" {
  description = "Subnet to launch the instances in."
  type        = string
}

variable "vpc_security_group_ids" {
  description = "Security groups for the instances."
  type        = list(string)
  default     = []
}

# The one variable that drives the whole fleet. The key pairs listed here must
# already exist in the region (see README for the aws cli command).
variable "instances" {
  description = "Instance name => settings."
  type = map(object({
    instance_type          = string
    root_volume_type       = string
    root_volume_size       = number
    key_name               = string
    root_volume_iops       = optional(number)
    root_volume_throughput = optional(number)
    protected              = optional(bool, false)
  }))

  default = {
    "web-1" = {
      instance_type    = "t3.micro"
      root_volume_type = "gp2"
      root_volume_size = 20
      key_name         = "assessment-web"
    }
    "app-1" = {
      instance_type    = "t3.small"
      root_volume_type = "gp3"
      root_volume_size = 30
      key_name         = "assessment-app"
    }
    "db-1" = {
      instance_type    = "m5.large"
      root_volume_type = "io2"
      root_volume_size = 100
      root_volume_iops = 3000
      key_name         = "assessment-db"
      protected        = true
    }
    "cache-1" = {
      instance_type    = "r5.large"
      root_volume_type = "io1"
      root_volume_size = 60
      root_volume_iops = 3000
      key_name         = "assessment-cache"
    }
    "batch-1" = {
      instance_type    = "c5.large"
      root_volume_type = "standard"
      root_volume_size = 40
      key_name         = "assessment-batch"
    }
  }
}
