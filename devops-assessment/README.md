# DevOps Assessment

Terraform + IAM assessment (5 tasks). Written explanations are in
[`NOTES.md`](NOTES.md).

```
task1-ec2/                  EC2 fleet module driven by one map variable
  modules/ec2-fleet/
  backend.tf                (Task 2) S3 backend + DynamoDB lock
task2-remote-state/bootstrap/   creates the state bucket + lock table
task3-iam/
  account-a/                groups, users, roleA, roleB
  account-b/                bucket, roleC
task4-ci-policy/            least-privilege policy for the ci user
task5-bugfix/               fixed trust + permissions policy
scripts/validate.sh         fmt + init + validate for every folder
```

## Run the validations

```bash
./scripts/validate.sh
```

It runs `terraform fmt -check`, `terraform init -backend=false` and
`terraform validate` in all six folders, and checks the JSON policy parses.
No AWS credentials are needed. The same script runs in GitHub Actions on every push.

## Deploying (needs AWS credentials)

Order matters:

1. `task2-remote-state/bootstrap`: `terraform init && terraform apply`
   (pick your own globally unique bucket name, and use the same name in
   `task1-ec2/backend.tf`).
2. Create the five key pairs in the target region, e.g.
   `aws ec2 create-key-pair --key-name assessment-web --query KeyMaterial --output text > assessment-web.pem`
   (repeat for `app`, `db`, `cache`, `batch`).
3. `task1-ec2`: copy `terraform.tfvars.example` to `terraform.tfvars`, fill it
   in, then `terraform init && terraform apply`.
4. `task3-iam/account-a` (profile for Account A), then `task3-iam/account-b`
   (profile for Account B).
5. `task4-ci-policy` (attaches the policy to the `ci` user from step 4).
6. `task5-bugfix` is a standalone fix; `terraform validate` is enough.

Account IDs `000000000000` / `111111111111` are the placeholders from the
assignment. Providers use `allowed_account_ids`, so replace them (variables
`account_a_id` / `account_b_id`) before applying to real accounts.
