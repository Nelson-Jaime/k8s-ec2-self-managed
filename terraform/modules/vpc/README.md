# Module: vpc

Creates a VPC with public subnets, an internet gateway, and route tables.
Designed for Kubernetes clusters where all nodes have public IPs (playground / dev pattern).

## Resources created

| Resource | Description |
|---|---|
| `aws_vpc` | VPC with DNS hostnames and DNS support enabled |
| `aws_internet_gateway` | IGW attached to the VPC |
| `aws_subnet.public` | One public subnet per AZ (count-driven) |
| `aws_route_table` | Single public route table with 0.0.0.0/0 → IGW |
| `aws_route_table_association` | Associates each subnet with the public route table |

## Usage

```hcl
module "vpc" {
  source  = "../../modules/vpc"
  project = "k8s-ec2-sm"
  env     = "mgmt"

  vpc_cidr            = "10.10.0.0/16"
  public_subnet_cidrs = ["10.10.1.0/24"]
  availability_zones  = ["us-east-1a"]
}
```

## Inputs

| Name | Type | Default | Required | Description |
|---|---|---|---|---|
| `project` | string | — | yes | Prefix for all resource names and tags |
| `env` | string | — | yes | Environment name (mgmt, staging, prod) |
| `vpc_cidr` | string | `10.0.0.0/16` | no | CIDR block for the VPC |
| `public_subnet_cidrs` | list(string) | `["10.0.1.0/24"]` | no | CIDR blocks for public subnets — one per AZ |
| `availability_zones` | list(string) | `["us-east-1a"]` | no | AZs — must match length of `public_subnet_cidrs` |

> A validation block enforces that `availability_zones` and `public_subnet_cidrs` have equal length.

## Outputs

| Name | Description |
|---|---|
| `vpc_id` | ID of the created VPC |
| `public_subnet_ids` | List of public subnet IDs |
| `vpc_cidr` | CIDR block of the VPC |

## Notes

- `map_public_ip_on_launch = true` is set on all subnets — nodes get public IPs automatically.
- For production, consider adding private subnets with NAT Gateways and placing nodes there.
- VPC CIDR blocks used across environments: mgmt `10.10/16`, staging `10.20/16`, prod `10.30/16` — no overlap by design.
