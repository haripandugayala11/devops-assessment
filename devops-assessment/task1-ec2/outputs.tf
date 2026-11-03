output "instance_ids" {
  description = "Instance name => instance ID."
  value       = module.fleet.instance_ids
}

output "private_ips" {
  description = "Instance name => private IP."
  value       = module.fleet.private_ips
}
