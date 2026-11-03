provider "aws" {
  region              = var.region
  allowed_account_ids = [var.account_a_id]
}

# Apply task3-iam/account-a first so that the ci user exists.
resource "aws_iam_user_policy" "ci" {
  name = "ci-pipeline-least-privilege"
  user = var.ci_user_name

  policy = templatefile("${path.module}/ci-policy.json.tpl", {
    region              = var.region
    account_id          = var.account_a_id
    ecr_repository      = var.ecr_repository
    ecs_cluster         = var.ecs_cluster
    ecs_service         = var.ecs_service
    task_execution_role = var.task_execution_role
    task_role           = var.task_role
    artifact_bucket     = var.artifact_bucket
  })
}
