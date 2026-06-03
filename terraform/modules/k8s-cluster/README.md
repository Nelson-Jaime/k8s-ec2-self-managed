# Module: k8s-cluster

Provisions all AWS resources needed to run a self-managed Kubernetes cluster:
EC2 instances for control plane and workers, security groups, an NLB for the API server, IAM, and an SSH key pair.

## Resources created

| Resource | Description |
|---|---|
| `aws_key_pair` | SSH key pair for Ansible access |
| `aws_iam_role` + `aws_iam_instance_profile` | Node IAM role with `AmazonSSMManagedInstanceCore` |
| `aws_security_group.cp` | Control plane SG (shell only — no inline rules) |
| `aws_security_group.worker` | Worker SG (shell only) |
| `aws_security_group.shared` | Shared SG applied to all nodes (SSH, Calico, intra-VPC) |
| `aws_vpc_security_group_ingress_rule.*` | Separate ingress rules per port/protocol (provider v5+ pattern) |
| `aws_vpc_security_group_egress_rule.*` | Separate egress rules |
| `aws_lb` | Network Load Balancer in front of the API server on port 6443 |
| `aws_lb_target_group` + `aws_lb_listener` | NLB target group and listener (TCP 6443) |
| `aws_lb_target_group_attachment` | Registers each CP instance with the NLB |
| `aws_instance.cp` | Control plane EC2 instances (count-driven) |
| `aws_instance.worker` | Worker EC2 instances (count-driven) |

## Security group rules

### Control plane SG
| Port | Protocol | Source | Purpose |
|---|---|---|---|
| 6443 | TCP | `api_allowed_cidr` | Kubernetes API server |
| 2379–2380 | TCP | CP SG (self) | etcd peer communication |
| 10250–10259 | TCP | CP SG (self) | kubelet, scheduler, controller-manager |
| 10250–10259 | TCP | Worker SG | kubelet health checks from workers |

### Worker SG
| Port | Protocol | Source | Purpose |
|---|---|---|---|
| 10250 | TCP | CP SG | kubelet from control plane |
| 30000–32767 | TCP | 0.0.0.0/0 | NodePort services |

### Shared SG (all nodes)
| Port | Protocol | Source | Purpose |
|---|---|---|---|
| 22 | TCP | `ssh_allowed_cidr` | SSH for Ansible |
| 179 | TCP | VPC CIDR | Calico BGP |
| 4789 | UDP | VPC CIDR | Calico VXLAN |
| all | all | VPC CIDR | Intra-cluster pod and service traffic |

## Usage

```hcl
module "cluster" {
  source  = "../../modules/k8s-cluster"
  project = "k8s-ec2-sm"
  env     = "mgmt"

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.public_subnet_ids
  vpc_cidr   = module.vpc.vpc_cidr

  cp_count             = 1
  worker_count         = 1
  cp_instance_type     = "t3.medium"
  worker_instance_type = "t3.small"
  ami_id               = data.aws_ami.ubuntu.id
  ssh_public_key       = var.ssh_public_key
}
```

## Inputs

| Name | Type | Default | Required | Description |
|---|---|---|---|---|
| `project` | string | — | yes | Prefix for all resource names |
| `env` | string | — | yes | Environment name |
| `vpc_id` | string | — | yes | VPC to place resources in |
| `subnet_ids` | list(string) | — | yes | Subnets for EC2 instances and NLB |
| `vpc_cidr` | string | — | yes | VPC CIDR for intra-cluster SG rules |
| `cp_count` | number | `1` | no | Control plane nodes — must be `1` (single) or `3` (HA) |
| `worker_count` | number | `1` | no | Worker nodes |
| `cp_instance_type` | string | `t3.medium` | no | EC2 instance type for CP nodes |
| `worker_instance_type` | string | `t3.small` | no | EC2 instance type for workers |
| `ssh_public_key` | string | — | yes | SSH public key material — set via `TF_VAR_ssh_public_key` |
| `ami_id` | string | — | yes | AMI ID — use `data "aws_ami"` in the calling env |
| `api_allowed_cidr` | string | `0.0.0.0/0` | no | CIDR allowed to reach the API server on 6443 |
| `ssh_allowed_cidr` | string | `0.0.0.0/0` | no | CIDR allowed to SSH into nodes |
| `nlb_internal` | bool | `false` | no | Set `true` to make the NLB internal (recommended for prod) |

## Outputs

| Name | Description |
|---|---|
| `cp_public_ips` | Public IPs of control plane nodes |
| `cp_private_ips` | Private IPs of control plane nodes |
| `worker_public_ips` | Public IPs of worker nodes |
| `worker_private_ips` | Private IPs of worker nodes |
| `nlb_dns_name` | NLB DNS name — used as `controlPlaneEndpoint` in kubeadm config |
| `cp_instance_ids` | EC2 instance IDs of CP nodes |
| `worker_instance_ids` | EC2 instance IDs of worker nodes |

## Notes

- Security groups use separate `aws_vpc_security_group_ingress_rule` resources (AWS provider v5+) rather than inline `ingress` blocks — this avoids the circular dependency cycle that occurs when `cp` and `worker` SGs cross-reference each other.
- EC2 instances use `count` — avoid removing nodes from the middle of the list as this causes address churn. Scale by adjusting the count at the end.
- Root EBS volumes are 30 GB gp3, encrypted at rest.
- The NLB health check polls port 6443 over TCP every 10 seconds.
