# NOTES

Short write-ups for the questions in the assignment. Code lives in the
`taskN-*` folders.

---

## Task 1: Multi-instance EC2

**How it is driven.** One variable, `instances` (a map of name -> settings),
creates all five instances with `for_each`. Add or remove a key and the fleet
changes, no new resource blocks. The defaults in `task1-ec2/variables.tf`:

| name    | type       | root volume | size   | key pair           |
|---------|------------|-------------|--------|--------------------|
| web-1   | t3.micro   | gp2         | 20 GiB | assessment-web     |
| app-1   | t3.small   | gp3         | 30 GiB | assessment-app     |
| db-1    | m5.large   | **io2** (3000 IOPS) | 100 GiB | assessment-db |
| cache-1 | r5.large   | **io1** (3000 IOPS) | 60 GiB  | assessment-cache |
| batch-1 | c5.large   | standard    | 40 GiB | assessment-batch   |

Everything differs per instance, and a variable validation fails the plan if
two instances share an instance type, volume type, size or key pair. (That is
strict for a general-purpose module; I kept it because the assignment asks for
it. Delete those validations if you want to reuse the module.) io1/io2
without `root_volume_iops` is also rejected at plan time.

Tags: every instance gets `Name`, `Environment`, `Owner`. The root volume is
tagged too, so cost reports are not full of untagged EBS.

Small extras: encrypted root volumes, IMDSv2 required.

**Which instance is protected and why: `db-1`.** It is the stateful one (the
database). If someone removes it from the map, renames the key, or changes
something that forces a replacement, Terraform would otherwise destroy the box
and its data without asking. With `prevent_destroy = true`, `plan`/`apply`
errors out instead. The other four are stateless and can be rebuilt from code.

**Why there are two `aws_instance` blocks.** `prevent_destroy` must be a literal
`true`/`false`; Terraform does not accept a variable or conditional in
`lifecycle`. So one `for_each` block cannot protect only one of its instances.
I keep a single input map and split it in two with `protected = true/false`:
one block for the protected instance(s), one for the rest. Outputs merge them
back into one map. Side effect worth knowing: flipping `protected` on an
existing instance moves it to the other block, which Terraform sees as
destroy + create. Use a `moved {}` block if you ever need to do that on a live
instance.

**Outputs:** `instance_ids` (name -> ID) and `private_ips` (name -> private IP).

---

## Task 2: Remote state and locking

**What is added.**
- `task2-remote-state/bootstrap`: S3 bucket (versioned, encrypted, public
  access blocked, TLS-only policy) and a DynamoDB table `terraform-state-locks`
  with hash key `LockID`. It is applied once with local state, because the
  backend cannot create itself.
- `task1-ec2/backend.tf`: the `s3` backend pointing at them, with
  `encrypt = true` and `dynamodb_table` set.

**What happens today (local state) if two people run `apply` at the same
time.** With no backend, state is a `terraform.tfstate` file in whoever's
working directory runs it, and nothing coordinates anyone. Two things can go
wrong:

1. *Each person has their own state file* (the normal case, each on their
   laptop). Both plans see "nothing exists yet", so both create five
   instances. You end up with 10 instances, and each state file only knows
   about its own five. Neither person can safely manage or destroy the other's.
2. *They share one file* (a shared drive, or committed to git). Both read the
   same starting state, both change infrastructure, and then both write it
   back. Last writer wins, the other's changes vanish from state, and the
   resources become orphans Terraform no longer tracks. A write at the same
   moment can also corrupt the file.

There is no lock, so Terraform cannot even warn about it.

**How the backend change prevents it.**
- State lives in one place (S3), so everyone plans against the same truth.
- Before `plan`/`apply` touches state, Terraform writes a lock item into
  DynamoDB using a conditional write ("only if no item with this `LockID`
  exists"). That is atomic, so only one run can win. The second person gets
  `Error acquiring the state lock` along with who holds it, the operation and
  when it started. They wait and retry (`-lock-timeout=5m` makes it retry for
  them). The lock is deleted when the run ends.
- Bucket versioning means a bad write can be rolled back to an earlier
  version.

Caveat: the lock only protects state, not AWS. It does not stop someone
changing resources by hand. Also, newer Terraform (1.10+) can lock with S3
alone (`use_lockfile = true`) and deprecates the DynamoDB option, but the
assignment asks for DynamoDB so that is what is used.

---

## Task 3: Multi-account IAM

**Layout.** `task3-iam/account-a` (000000000000) and `task3-iam/account-b`
(111111111111). Apply A first: IAM rejects a trust policy naming a role that
does not exist, and roleC trusts roleB.

**Who can do what (my reading of the brief).**
- `group1` (`engine`, `ci`): programmatic only. The users have no login
  profile, so no console password at all. Their one group permission is to
  assume roleB. (`ci` also gets the Task 4 policy.)
- `group2` (`alice.smith`, `bob.jones`): console + CLI. They have console
  passwords (reset required at first sign-in) and can manage their own
  password and MFA. I read "full access" as *kinds of access* (console and CLI),
  not "give two people admin directly". Their admin power comes through
  assuming roleA, which requires MFA. If the intention was to attach admin
  straight to the group, that is a one-line change, but I would not recommend it.
- `roleA`: `Allow NotAction iam:* on *`. Everything except IAM, and trusted
  only by the two group2 users with MFA present. Using `NotAction` also
  blocks `iam:PassRole`, so roleA cannot escalate by handing a powerful role
  to another service.
- `roleB`: trusted by `engine` and `ci` only. Its sole permission is
  `sts:AssumeRole` on `arn:aws:iam::111111111111:role/roleC`.
- `roleC` (Account B): full `s3:*` on one bucket (bucket ARN and `bucket/*`),
  trusted only by `arn:aws:iam::000000000000:role/roleB`.

Cross-account assume-role needs **both** sides: roleB's policy must allow it
(Account A) and roleC's trust policy must allow roleB (Account B).

Access keys are not created by Terraform on purpose, because the secret would
be stored in plain text in state. Create them out of band if needed.

### Q: Would I really give `engine` and `ci` IAM users with access keys in production?

No. Long-lived access keys are the thing I try hardest to avoid:

- They never expire on their own. They leak through git history, build logs,
  laptops and screenshots, and a leaked key works from anywhere until someone
  notices.
- Rotation is manual, so in practice it does not happen.
- When many systems share a key, CloudTrail cannot tell you which of them did
  something.

What I would do instead:
- **`ci`**: federate the pipeline with OIDC (e.g. GitHub Actions or GitLab
  OIDC provider in IAM). The job exchanges its short-lived token for temporary
  credentials by assuming a role, with a trust condition locked to the exact
  repo and branch. No stored secret at all.
- **`engine`** (a service/workload): an IAM role attached to the compute (ECS
  task role, EC2 instance profile, or IRSA on EKS), so credentials are
  temporary and rotate automatically.
- **Humans**: IAM Identity Center (SSO) with MFA rather than IAM users.

If a key truly cannot be avoided (e.g. a third-party system that cannot
federate), I would keep it to least privilege, add a source-IP condition,
rotate it on a schedule, store it in Secrets Manager, and alert on its use
and on unused keys. I built IAM users here because the assignment asks for
them.

### Q: In roleC's trust policy, why does it matter whether you trust the whole Account A root vs. roleB's specific ARN?

`arn:aws:iam::000000000000:root` does not mean "the root user". It means
"anyone in Account A whom Account A decides to allow". Account B is then
delegating the decision to Account A: any principal in A with
`sts:AssumeRole` on roleC in its own identity policy can assume it. That is
far wider than we want, and Account B has no say in who gets in.

In this very setup that would be a problem: `roleA` is allowed everything
except IAM, which includes `sts:AssumeRole` on `*`. If roleC trusted the
Account A root, roleA (and the group2 admins) could assume roleC and get full
access to the bucket, even though the requirement is "only roleB". The same
goes for any future role or user in A that gets a broad policy.

Trusting `role/roleB` specifically means that Account B enforces the rule
itself. Nothing else in A can assume roleC, however much A's
policies change, and a mistake in Account A cannot silently open Account B.
It is the least-privilege and blast-radius principle applied to the trust
boundary. (IAM also stores the ARN as the role's internal unique ID, so
deleting and recreating roleB breaks the trust until roleC's trust policy is
re-applied. That is a feature: a lookalike role with the same name cannot
take over.)

---

## Task 4: Least-privilege policy for `ci`

Policy: `task4-ci-policy/ci-policy.json.tpl` (a template; the values are
filled in by Terraform). A rendered copy with the default values is in
`ci-policy.rendered.example.json`. It allows exactly:

| Need | Actions | Scoped to |
|------|---------|-----------|
| Docker login | `ecr:GetAuthorizationToken` | `*` (AWS does not support resource scoping for this action) |
| Push image | `BatchCheckLayerAvailability`, `InitiateLayerUpload`, `UploadLayerPart`, `CompleteLayerUpload`, `PutImage` | the one repository ARN |
| New task definition | `ecs:RegisterTaskDefinition`, `ecs:DescribeTaskDefinition` | `*` (task definitions cannot be scoped before they exist) |
| Deploy | `ecs:UpdateService`, `ecs:DescribeServices` | the one service ARN |
| Roles in the task def | `iam:PassRole` | only the task and execution role ARNs, only when passed to `ecs-tasks.amazonaws.com` |
| Read artifacts | `s3:ListBucket`, `s3:GetObject` | the one bucket / its objects |

**What I deliberately left out, and why.**
- **Pulling images** (`BatchGetImage`, `GetDownloadUrlForLayer`): pushing does
  not need them, and pull access lets a compromised pipeline read every image.
- **`ecr:CreateRepository`, `DeleteRepository`, `BatchDeleteImage`,
  `PutLifecyclePolicy`, `SetRepositoryPolicy`**: CI ships images, it does not
  manage the registry. Without delete it cannot wipe our images.
- **`ecs:CreateService`, `DeleteService`, `RunTask`, `StopTask`, `UpdateCluster`,
  `DeregisterTaskDefinition`**: the service already exists, and CI only moves
  it to a new revision. A new service or ad-hoc task could run arbitrary code
  in our network.
- **Any S3 write** (`PutObject`, `DeleteObject`, ACL/policy actions): the
  brief says read only. That also stops a compromised CI from tampering with
  artifacts. Also left out: `GetBucketLocation`, `GetObjectVersion`, since
  nothing here needs them. Add them if the build tooling asks.
- **`iam:*` other than `PassRole`**: `PassRole` is unavoidable, since
  registering a task definition that references roles requires it. I narrowed
  it to two named roles plus the service condition, because an open `PassRole`
  is the classic privilege-escalation path.
- **Logs, KMS, Secrets Manager, SSM, EC2, ELB, etc.**: not part of the three
  jobs. If the ECR repo or bucket is encrypted with a customer-managed KMS
  key, a narrow `kms:` statement would be needed; the key was not in scope.
- **No managed policies** (`PowerUserAccess`, `AmazonECS_FullAccess`, ...):
  they are far broader than the three jobs.

The `ci` user also has no direct permission to Account B; that goes only
through roleB.

---

## Task 5: Find and fix the bug

Fixed code: `task5-bugfix/main.tf`. The broken original is in
`original_broken.tf.txt`.

**Bug 1, trust policy: the principal is `user/roleB`, but roleB is a role.**
The ARN `arn:aws:iam::000000000000:user/roleB` points to an IAM *user* named
roleB. That is a different kind of entity from the *role* named roleB, and
no such user exists (and if one did, it would be the wrong thing to trust).
IAM validates principals when it creates the role, so `CreateRole` fails with
`MalformedPolicyDocument: Invalid principal in policy`. Even if it were
accepted, roleB's session ARN is `...:assumed-role/roleB/...`, which can never
match a user ARN, so roleB could never assume roleC. Fix: use
`arn:aws:iam::000000000000:role/roleB`.

**Bug 2, permissions policy: `s3:*` on `Resource = "*"`.**
This is not a syntax error, but it breaks the intent. roleC is meant to have
full access to one named bucket, and `"*"` gives it every action on every
bucket (and object) in Account B, including ones created later. It also hides
the real need to write two resources. Fix: scope it to the bucket and to its
objects:

```
"arn:aws:s3:::<bucket>"      # bucket-level actions (ListBucket, bucket policy ...)
"arn:aws:s3:::<bucket>/*"    # object-level actions (Get/Put/DeleteObject ...)
```

Both are needed because bucket actions apply to the bucket ARN and object
actions apply to `bucket/*`; with only one of them half the actions silently
do nothing.
