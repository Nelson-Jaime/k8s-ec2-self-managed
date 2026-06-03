# Scripts

## gen-inventory.py

Reads `terraform output -json` from stdin and writes an Ansible `hosts.ini` inventory file for the given environment.

### Why this script exists

Terraform knows the EC2 public IPs and NLB DNS name; Ansible needs them in `hosts.ini` format. This script bridges the two — no manual copy-pasting of IPs between tools.

### Usage

Run from the **project root** after `terraform apply`:

```bash
terraform -chdir=terraform/envs/<env> output -json | python3 scripts/gen-inventory.py <env>
```

Examples:

```bash
terraform -chdir=terraform/envs/mgmt output -json | python3 scripts/gen-inventory.py mgmt
terraform -chdir=terraform/envs/staging output -json | python3 scripts/gen-inventory.py staging
terraform -chdir=terraform/envs/prod output -json | python3 scripts/gen-inventory.py prod
```

Output is written to `ansible/inventories/<env>/hosts.ini` (created if it doesn't exist).

### SSH key override

By default the script uses `~/.ssh/id_ed25519`. Override with the `SSH_PRIVATE_KEY` environment variable:

```bash
SSH_PRIVATE_KEY=~/.ssh/my-other-key \
  terraform -chdir=terraform/envs/mgmt output -json | python3 scripts/gen-inventory.py mgmt
```

### Output format

```ini
# Generated for env: mgmt
# NLB DNS: k8s-ec2-sm-mgmt-api-nlb-<id>.elb.us-east-1.amazonaws.com

[control_plane_init]
<cp-1-public-ip> ansible_user=ubuntu ansible_ssh_private_key_file=/home/user/.ssh/id_ed25519 nlb_dns_name=<nlb-dns>

[control_plane_join]
# empty for single CP envs (mgmt, staging)
# populated for prod (cp_count=3)

[workers]
<worker-1-public-ip> ansible_user=ubuntu ansible_ssh_private_key_file=/home/user/.ssh/id_ed25519

[all:vars]
cluster_name=mgmt
nlb_dns_name=<nlb-dns>
```

### Inventory groups

| Group | Hosts | Used by role |
|---|---|---|
| `control_plane_init` | First CP node only | `control-plane-init` |
| `control_plane_join` | Remaining CP nodes (empty when `cp_count=1`) | `control-plane-join` |
| `workers` | All worker nodes | `worker` |

### Terraform outputs consumed

| Output | Description |
|---|---|
| `cp_public_ips` | List of CP public IPs — first becomes `control_plane_init`, rest become `control_plane_join` |
| `worker_public_ips` | List of worker public IPs |
| `nlb_dns_name` | NLB DNS — set as host var and `[all:vars]` for kubeadm config templating |
| `cp_count` | Number of CP nodes — used to determine single vs HA topology |

### Requirements

- Python 3.6+
- No third-party dependencies — stdlib only (`json`, `os`, `sys`, `pathlib`)
