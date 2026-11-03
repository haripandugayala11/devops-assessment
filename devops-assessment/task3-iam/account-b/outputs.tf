output "role_c_arn" {
  value = aws_iam_role.role_c.arn
}

output "bucket" {
  value = aws_s3_bucket.shared.id
}
