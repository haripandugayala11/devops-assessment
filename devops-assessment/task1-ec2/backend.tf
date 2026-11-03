# Remote state + locking. The bucket and table are created by
# ../task2-remote-state/bootstrap (apply that first).
# Backend blocks cannot use variables, so the names are literals: change the
# bucket name to the one you used in the bootstrap step.
terraform {
  backend "s3" {
    bucket         = "devops-assessment-tfstate-change-me"
    key            = "task1-ec2/terraform.tfstate"
    region         = "ap-south-1"
    dynamodb_table = "terraform-state-locks"
    encrypt        = true
  }
}
