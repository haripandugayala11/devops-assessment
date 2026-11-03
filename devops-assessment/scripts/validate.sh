#!/usr/bin/env bash
# Runs every check I could think of. Needs terraform >= 1.5 and jq.
# No AWS credentials required: init uses -backend=false and validate is offline
# (the provider plugin is downloaded, so you do need internet for init).
set -euo pipefail
cd "$(dirname "$0")/.."

echo "==> terraform fmt"
terraform fmt -check -recursive

DIRS=(
  task1-ec2
  task2-remote-state/bootstrap
  task3-iam/account-a
  task3-iam/account-b
  task4-ci-policy
  task5-bugfix
)

for d in "${DIRS[@]}"; do
  echo "==> validate $d"
  terraform -chdir="$d" init -backend=false -input=false -no-color >/dev/null
  terraform -chdir="$d" validate -no-color
done

echo "==> JSON policy files parse"
jq empty task4-ci-policy/ci-policy.rendered.example.json
echo "All checks passed."
