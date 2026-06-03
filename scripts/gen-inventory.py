#!/usr/bin/env python3
"""
Reads `terraform output -json` from stdin and writes an Ansible hosts.ini
to ansible/inventories/<env>/hosts.ini.

Usage:
  terraform -chdir=terraform/envs/<env> output -json | python3 scripts/gen-inventory.py <env>
"""
import json
import os
import sys
from pathlib import Path

if len(sys.argv) < 2:
    print("Usage: gen-inventory.py <env>", file=sys.stderr)
    sys.exit(1)

env = sys.argv[1]
tf_output = json.load(sys.stdin)

cp_ips = tf_output["cp_public_ips"]["value"]
worker_ips = tf_output["worker_public_ips"]["value"]
nlb_dns = tf_output["nlb_dns_name"]["value"]
cp_count = tf_output.get("cp_count", {}).get("value", len(cp_ips))

ssh_key = Path(os.environ.get("SSH_PRIVATE_KEY", "~/.ssh/id_ed25519")).expanduser()

lines = [
    f"# Generated for env: {env}",
    f"# NLB DNS: {nlb_dns}",
    "",
    "[control_plane_init]",
    f"{cp_ips[0]} ansible_user=ubuntu ansible_ssh_private_key_file={ssh_key} nlb_dns_name={nlb_dns}",
    "",
]

if len(cp_ips) > 1:
    lines.append("[control_plane_join]")
    for ip in cp_ips[1:]:
        lines.append(
            f"{ip} ansible_user=ubuntu ansible_ssh_private_key_file={ssh_key} nlb_dns_name={nlb_dns}"
        )
    lines.append("")
else:
    lines += ["[control_plane_join]", ""]

lines.append("[workers]")
for ip in worker_ips:
    lines.append(
        f"{ip} ansible_user=ubuntu ansible_ssh_private_key_file={ssh_key}"
    )
lines.append("")

lines += [
    "[all:vars]",
    f"cluster_name={env}",
    f"nlb_dns_name={nlb_dns}",
]

out_path = Path(f"ansible/inventories/{env}/hosts.ini")
out_path.parent.mkdir(parents=True, exist_ok=True)
out_path.write_text("\n".join(lines) + "\n")
print(f"Wrote {out_path}")
