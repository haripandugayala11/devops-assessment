provider "aws" {
  region              = var.region
  allowed_account_ids = [var.account_b_id]
}

resource "aws_s3_bucket" "shared" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_public_access_block" "shared" {
  bucket = aws_s3_bucket.shared.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Trust ONLY roleB's ARN, not the Account A root. Account A must be applied
# first, because IAM refuses a trust policy that points at a role that does
# not exist yet.
data "aws_iam_policy_document" "role_c_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${var.account_a_id}:role/roleB"]
    }
  }
}

resource "aws_iam_role" "role_c" {
  name               = "roleC"
  assume_role_policy = data.aws_iam_policy_document.role_c_trust.json
}

data "aws_iam_policy_document" "role_c_s3" {
  statement {
    sid       = "BucketLevel"
    effect    = "Allow"
    actions   = ["s3:*"]
    resources = [aws_s3_bucket.shared.arn]
  }

  statement {
    sid       = "ObjectLevel"
    effect    = "Allow"
    actions   = ["s3:*"]
    resources = ["${aws_s3_bucket.shared.arn}/*"]
  }
}

resource "aws_iam_role_policy" "role_c_s3" {
  name   = "roleC-s3-single-bucket"
  role   = aws_iam_role.role_c.id
  policy = data.aws_iam_policy_document.role_c_s3.json
}
