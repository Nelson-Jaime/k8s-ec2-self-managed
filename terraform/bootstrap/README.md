# Bootstrap: Terraform State Backend

Creates the S3 bucket and enables native S3 state locking used as the remote backend for all three environment state files.

**Run this once before provisioning any environment.**

## Resources created

| Resource | Description |
|---|---|
| `aws_s3_bucket` | State bucket — name: `<project>-tfstate-<account_id>` |
| `aws_s3_bucket_versioning` | Versioning enabled — allows state rollback |
| `aws_s3_bucket_server_side_encryption_configuration` | AES256 encryption at rest |
| `aws_s3_bucket_public_access_block` | All public access blocked |
| `aws_dynamodb_table` | Lock table (kept for compatibility) — name: `<project>-tfstate-lock` |

> Both the S3 bucket and DynamoDB table have `prevent_destroy = true`. Remove the lifecycle block before running `terraform destroy`.

## Usage

```bash
cd terraform/bootstrap
terraform init
terraform apply
```

Then copy the outputs into each env's `main.tf` backend block:

```hcl
backend "s3" {
  bucket       = "<s3_bucket_name output>"
  key          = "mgmt/terraform.tfstate"   # change per env
  region       = "us-east-1"
  use_lockfile = true
  encrypt      = true
}
```

## Inputs

| Name | Type | Default | Description |
|---|---|---|---|
| `aws_region` | string | `us-east-1` | Region to create resources in |
| `project` | string | `k8s-ec2-sm` | Prefix used for bucket and table names |

## Outputs

| Name | Description |
|---|---|
| `s3_bucket_name` | Full bucket name including account ID suffix |
| `dynamodb_table_name` | DynamoDB table name for state locking |

## Notes

- The bucket name includes the AWS account ID to ensure global uniqueness.
- Use `use_lockfile = true` (Terraform 1.10+) in env backend configs — this uses native S3 conditional writes for locking, making DynamoDB optional.
- State keys follow the pattern `<env>/terraform.tfstate` — one key per environment in the same bucket.
