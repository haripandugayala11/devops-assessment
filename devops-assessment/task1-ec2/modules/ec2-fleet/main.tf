data "aws_ami" "al2023" {
  count = var.ami_id == null ? 1 : 0

  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

locals {
  ami_id = var.ami_id != null ? var.ami_id : data.aws_ami.al2023[0].id

  common_tags = {
    Environment = var.environment
    Owner       = var.owner
  }

  # prevent_destroy has to be a literal true/false, Terraform does not allow a
  # variable or conditional there. So one resource block cannot protect only
  # some of its for_each instances. I split the single input map in two and
  # keep one block for the protected instance(s) and one for everything else.
  protected_instances = { for name, cfg in var.instances : name => cfg if cfg.protected }
  regular_instances   = { for name, cfg in var.instances : name => cfg if !cfg.protected }
}

resource "aws_instance" "protected" {
  for_each = local.protected_instances

  ami                    = local.ami_id
  instance_type          = each.value.instance_type
  key_name               = each.value.key_name
  subnet_id              = var.subnet_id
  vpc_security_group_ids = var.vpc_security_group_ids

  root_block_device {
    volume_type           = each.value.root_volume_type
    volume_size           = each.value.root_volume_size
    iops                  = each.value.root_volume_iops
    throughput            = each.value.root_volume_throughput
    encrypted             = true
    delete_on_termination = true

    tags = merge(local.common_tags, { Name = "${each.key}-root" })
  }

  metadata_options {
    http_tokens = "required" # IMDSv2 only
  }

  tags = merge(local.common_tags, { Name = each.key })

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_instance" "regular" {
  for_each = local.regular_instances

  ami                    = local.ami_id
  instance_type          = each.value.instance_type
  key_name               = each.value.key_name
  subnet_id              = var.subnet_id
  vpc_security_group_ids = var.vpc_security_group_ids

  root_block_device {
    volume_type           = each.value.root_volume_type
    volume_size           = each.value.root_volume_size
    iops                  = each.value.root_volume_iops
    throughput            = each.value.root_volume_throughput
    encrypted             = true
    delete_on_termination = true

    tags = merge(local.common_tags, { Name = "${each.key}-root" })
  }

  metadata_options {
    http_tokens = "required" # IMDSv2 only
  }

  tags = merge(local.common_tags, { Name = each.key })
}

locals {
  all_instances = merge(aws_instance.protected, aws_instance.regular)
}
