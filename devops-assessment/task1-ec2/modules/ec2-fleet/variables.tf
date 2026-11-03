variable "instances" {
  description = <<-EOT
    Map of instance name => settings. This is the single input that drives all
    the EC2 instances. Add or remove a key to add or remove an instance.

    protected = true puts the instance in the resource that has
    lifecycle { prevent_destroy = true } (see main.tf for why it is split).
  EOT

  type = map(object({
    instance_type          = string
    root_volume_type       = string
    root_volume_size       = number
    key_name               = string
    root_volume_iops       = optional(number)
    root_volume_throughput = optional(number)
    protected              = optional(bool, false)
  }))

  validation {
    condition = alltrue([
      for v in values(var.instances) :
      contains(["gp2", "gp3", "io1", "io2", "standard"], v.root_volume_type)
    ])
    error_message = "root_volume_type must be one of gp2, gp3, io1, io2, standard (st1/sc1 cannot be boot volumes)."
  }

  validation {
    condition = alltrue([
      for v in values(var.instances) :
      contains(["io1", "io2"], v.root_volume_type) ? v.root_volume_iops != null : true
    ])
    error_message = "io1 and io2 volumes need root_volume_iops to be set."
  }

  validation {
    condition     = length(distinct([for v in values(var.instances) : v.key_name])) == length(var.instances)
    error_message = "Every instance must use a different key pair."
  }

  validation {
    condition     = length(distinct([for v in values(var.instances) : v.instance_type])) == length(var.instances)
    error_message = "Every instance must use a different instance type."
  }

  validation {
    condition     = length(distinct([for v in values(var.instances) : v.root_volume_type])) == length(var.instances)
    error_message = "Every instance must use a different root volume type."
  }

  validation {
    condition     = length(distinct([for v in values(var.instances) : v.root_volume_size])) == length(var.instances)
    error_message = "Every instance must use a different root volume size."
  }
}

variable "environment" {
  description = "Value for the Environment tag."
  type        = string
}

variable "owner" {
  description = "Value for the Owner tag."
  type        = string
}

variable "subnet_id" {
  description = "Subnet the instances are launched into."
  type        = string
}

variable "vpc_security_group_ids" {
  description = "Security groups attached to every instance."
  type        = list(string)
  default     = []
}

variable "ami_id" {
  description = "AMI to use. If null, the latest Amazon Linux 2023 x86_64 AMI is looked up."
  type        = string
  default     = null
}
