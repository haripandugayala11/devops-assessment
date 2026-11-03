output "role_a_arn" {
  value = aws_iam_role.role_a.arn
}

output "role_b_arn" {
  value = aws_iam_role.role_b.arn
}

output "group1_users" {
  value = [for u in aws_iam_user.programmatic : u.name]
}

output "group2_users" {
  value = [for u in aws_iam_user.console : u.name]
}
