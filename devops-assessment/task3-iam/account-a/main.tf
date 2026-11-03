provider "aws" {
  region              = var.region
  allowed_account_ids = [var.account_a_id] # safety net against applying to the wrong account
}

locals {
  programmatic_users = ["engine", "ci"]
  role_c_arn         = "arn:aws:iam::${var.account_b_id}:role/roleC"
}

# ---------------------------------------------------------------- users ----

resource "aws_iam_user" "programmatic" {
  for_each = toset(local.programmatic_users)
  name     = each.key
}

resource "aws_iam_user" "console" {
  for_each = toset(var.console_users)
  name     = each.key
}

# group1 members get NO login profile, so they have no console password.
# Their access keys are created by hand/out of band so that the secret never
# lands in Terraform state.

resource "aws_iam_user_login_profile" "console" {
  for_each = aws_iam_user.console

  user                    = each.value.name
  password_reset_required = true
  pgp_key                 = var.pgp_key

  lifecycle {
    ignore_changes = [password_length, password_reset_required, pgp_key]
  }
}

# --------------------------------------------------------------- groups ----

resource "aws_iam_group" "group1" {
  name = "group1" # CLI / programmatic only
}

resource "aws_iam_group" "group2" {
  name = "group2" # console + CLI
}

resource "aws_iam_group_membership" "group1" {
  name  = "group1-membership"
  group = aws_iam_group.group1.name
  users = [for u in aws_iam_user.programmatic : u.name]
}

resource "aws_iam_group_membership" "group2" {
  name  = "group2-membership"
  group = aws_iam_group.group2.name
  users = [for u in aws_iam_user.console : u.name]
}

# group1 can do one thing: assume roleB.
resource "aws_iam_group_policy" "group1_assume_role_b" {
  name  = "assume-roleB"
  group = aws_iam_group.group1.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "sts:AssumeRole"
      Resource = aws_iam_role.role_b.arn
    }]
  })
}

# group2 can assume roleA and manage its own password / MFA. The $$ is
# Terraform's escape so that IAM sees the literal ${aws:username} variable.
resource "aws_iam_group_policy" "group2_console" {
  name  = "assume-roleA-and-self-service"
  group = aws_iam_group.group2.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "AssumeRoleA"
        Effect   = "Allow"
        Action   = "sts:AssumeRole"
        Resource = aws_iam_role.role_a.arn
      },
      {
        Sid    = "ManageOwnPasswordAndMfa"
        Effect = "Allow"
        Action = [
          "iam:ChangePassword",
          "iam:GetUser",
          "iam:ListMFADevices",
          "iam:CreateVirtualMFADevice",
          "iam:EnableMFADevice",
          "iam:ResyncMFADevice",
        ]
        Resource = [
          "arn:aws:iam::${var.account_a_id}:user/$${aws:username}",
          "arn:aws:iam::${var.account_a_id}:mfa/$${aws:username}",
        ]
      },
      {
        Sid      = "ReadPasswordPolicyAndListMfa"
        Effect   = "Allow"
        Action   = ["iam:GetAccountPasswordPolicy", "iam:ListVirtualMFADevices"]
        Resource = "*"
      },
    ]
  })
}

# ---------------------------------------------------------------- roleA ----
# Admin on everything except IAM. Trusted only by the group2 users and only
# when they signed in with MFA.

data "aws_iam_policy_document" "role_a_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = [for u in aws_iam_user.console : u.arn]
    }

    condition {
      test     = "Bool"
      variable = "aws:MultiFactorAuthPresent"
      values   = ["true"]
    }
  }
}

resource "aws_iam_role" "role_a" {
  name               = "roleA"
  assume_role_policy = data.aws_iam_policy_document.role_a_trust.json
}

resource "aws_iam_role_policy" "role_a_admin_no_iam" {
  name = "admin-except-iam"
  role = aws_iam_role.role_a.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      NotAction = "iam:*"
      Resource  = "*"
    }]
  })
}

# ---------------------------------------------------------------- roleB ----
# Trusted by engine and ci. Its only permission: assume roleC in Account B.

data "aws_iam_policy_document" "role_b_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = [for u in aws_iam_user.programmatic : u.arn]
    }
  }
}

resource "aws_iam_role" "role_b" {
  name               = "roleB"
  assume_role_policy = data.aws_iam_policy_document.role_b_trust.json
}

resource "aws_iam_role_policy" "role_b_assume_role_c" {
  name = "assume-roleC-in-account-b"
  role = aws_iam_role.role_b.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "sts:AssumeRole"
      Resource = local.role_c_arn
    }]
  })
}
