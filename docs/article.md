# Terraform from Zero to Production — A Practical, Team-Ready Guide (with Starter Repo)

*By your AI co-pilot — tailored for busy engineers who want a clean, reproducible setup.*

> **What you’ll build:** a production-grade Terraform layout for AWS with remote state (S3 + DynamoDB), per-environment directories, a simple VPC + EC2 example (Nginx), and CI via GitHub Actions using OIDC (no long-lived AWS keys).

---

## 1) Why Terraform (and why this layout)

**Infrastructure as Code (IaC)** lets you version, review, test, and ship infra like application code. Terraform is declarative: you specify the desired state, Terraform computes the plan to reach it, and maintains a **state** for drift-aware updates.

This starter splits concerns cleanly:

* **Bootstrap** (one-time): create a bucket/table for **remote state & locks**.
* **Environments**: `infra/envs/dev` and `infra/envs/prod` hold concrete stacks.
* **Modules**: reusable building blocks (`infra/modules/app_ec2` here).

Benefits:

* Easy onboarding and review (`plan` in PRs).
* No shared credentials: **OIDC**-based deploys from GitHub Actions.
* Batteries-included hygiene: fmt/validate, clear outputs, and safe defaults.

---

## 2) Core Terraform mental model in 90 seconds

* **Providers**: plugins for a platform (AWS, Azure, GCP, K8s).
* **Resources**: things you create/manage (S3, EC2, VPC).
* **Data sources**: read-only lookups (e.g., the latest AMI ID).
* **State**: JSON map of real-world objects ↔ Terraform resources.
* **Plan → Apply**: preview then execute.
* **Modules**: groups of resources with inputs/outputs for reuse.

Key files you’ll see:

* `versions.tf` — Terraform & provider constraints.
* `providers.tf` — provider config (e.g., `region`).
* `variables.tf` — typed inputs with defaults.
* `main.tf` — your stack.
* `outputs.tf` — export useful values.

---

## 3) Remote state & locking: bootstrap first

Teams should **not** keep state locally. Remote state enables collaboration and prevents races with **locking**.

We use **S3** (versioned, encrypted) and **DynamoDB** locks. The *bootstrap* stack (`infra/global/bootstrap`) provisions them. Then environments (dev/prod) point their backends at the created bucket + table via `backend.hcl` and:

```bash
terraform init -backend-config=backend.hcl
```

**Why separate bootstrap?** Chicken-and-egg: you need remote state to manage infra, but remote state infra itself must be created *somehow*. Run bootstrap once per AWS account/region.

---

## 4) Environments: directories vs workspaces

You’ll see **per-environment directories** (`envs/dev`, `envs/prod`). This makes diffs, variables, and CI straightforward. **Workspaces** can be useful, but they hide differences in a single directory; many teams prefer explicit directories for clarity and safer review.

Pattern:

* Each env has its **own backend** (path/key in the same S3 bucket) and **var values**.
* You can promote by copying TF code and adjusting inputs, or use shared modules with env-specific wrappers.

---

## 5) The example stack (what you deploy here)

* A minimal **VPC** (via community module) with two public subnets.
* An **EC2 Security Group** open to HTTP/80 (and *temporarily* SSH/22 for demo).
* A **single EC2 instance** with **Nginx** installed via `user_data`.
* Helpful **outputs**: public IP and `web_url`.

This is intentionally simple. In real apps you’d add:

* **Private subnets + NAT**; an **ALB** fronting **ECS Fargate** or **EKS**.
* TLS termination (ACM) + DNS (Route 53).
* Secrets/config via **SSM Parameter Store** or **Secrets Manager**.
* Observability (CloudWatch, OpenTelemetry), backups, IAM boundaries, etc.

---

## 6) CI/CD without secrets: GitHub OIDC → AWS

The repo ships a GitHub Actions workflow that uses **OIDC** to obtain short-lived AWS credentials at runtime. No static `AWS_ACCESS_KEY_ID`/`SECRET_ACCESS_KEY` in repo or settings.

Steps (once):

1. Create an **AWS IAM Role** that trusts your GitHub org/repo via OIDC.
2. Attach a policy allowing `plan/apply` to your target resources (principle of least privilege).
3. Store role ARN in the repo secret `AWS_TERRAFORM_ROLE_ARN`. The workflow handles the rest.

This reduces risk and simplifies rotation/compliance.

---

## 7) Developer workflow

```bash
# Format + validate
terraform fmt -recursive
terraform validate

# Preview changes
terraform plan

# Apply
terraform apply

# Destroy (be careful; prefer separate AWS accounts for prod)
terraform destroy
```

Pro tips:

* Use **descriptive resource names** (`project`, `env` prefixes).
* Keep **inputs minimal** in modules; expose only what callers need.
* Use **`locals {}`** for computed values and to avoid duplication.
* Prefer `for_each` over `count` for stable addressing and safer diffs.
* Keep **state moves** explicit with `moved` blocks when refactoring resources.

---

## 8) Testing, linting, and policy

Options you can add later:

* **tflint** and **tfsec/checkov** for static analysis.
* **Infracost** for spend awareness in PRs.
* **Terratest** (Go) for integration tests (apply → assert → destroy) on ephemeral stacks.
* **OPA/Conftest** or Sentinel for policy gates.

---

## 9) Common pitfalls (and quick fixes)

* **S3 bucket name already taken** → pick a unique name (bucket names are global).
* **Forgetting backend config** → teammates clobber each other. Use `backend.hcl` and docs.
* **Manual console edits** → cause *drift*. Run `plan` often; decide to import or revert.
* **Too-open Security Groups** → lock down SSH to your IP; use ALB + HTTPS for prod.
* **Long-lived keys in CI** → switch to OIDC role assumption.

---

## 10) What to change for your project

* **Names & regions** in `bootstrap` and `env` vars.
* **Module inputs** (instance sizes, AMIs, ports).
* Replace the EC2 example with your real workload (ECS/EKS/Serverless), but keep the same structure and CI.

---

## How to use this repo now

1. **Bootstrap remote state** (one-time per AWS account/region):

```bash
cd infra/global/bootstrap
terraform init
terraform apply -auto-approve \
  -var='aws_region=us-east-1' \
  -var='state_bucket_name=tf-state-YOUR-UNIQUE-NAME' \
  -var='dynamodb_table_name=tf-locks-YOUR-NAME'
```

2. **Wire the dev backend**:

* Edit `infra/envs/dev/backend.hcl` (bucket, region, table).
* Then:

```bash
cd ../../envs/dev
terraform init -backend-config=backend.hcl
terraform apply -auto-approve
terraform output web_url
```

3. **Enable CI (optional now, great later)**:

* In AWS: create an IAM role that trusts your GitHub repo via OIDC.
* Add the role ARN to repo secrets as `AWS_TERRAFORM_ROLE_ARN`.
* Push to `main` — the workflow in `.github/workflows/terraform-dev.yml` will run.
