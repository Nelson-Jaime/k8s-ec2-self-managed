# Role: control-plane-join

Joins additional control plane nodes to an existing cluster for high-availability (HA) setups.

Runs on hosts in the `[control_plane_join]` inventory group. This group is empty when `cp_count = 1` (single control plane), so the role is effectively a no-op for mgmt and staging.

## Tasks

| Task | Description |
|---|---|
| Check if already joined | Stats `/etc/kubernetes/admin.conf` — skips join if it exists |
| Join as additional control plane | Runs `kubeadm join` with `--control-plane` and `--certificate-key` flags |

## Join command format

```
<worker_join_command> --control-plane --certificate-key <cp_certificate_key>
```

Where:
- `worker_join_command` — the base `kubeadm join <endpoint> --token ... --discovery-token-ca-cert-hash ...` string set by `control-plane-init`
- `cp_certificate_key` — the certificate key set by `control-plane-init` (valid for 2 hours)

## Variables

| Variable | Source | Description |
|---|---|---|
| `worker_join_command` | Fact from `control-plane-init` | Base kubeadm join command |
| `cp_certificate_key` | Fact from `control-plane-init` | Certificate key for CP node join |

## Notes

- The `site.yml` playbook runs this role with `serial: 1` — additional CP nodes join one at a time to avoid etcd quorum issues.
- The role is idempotent — presence of `/etc/kubernetes/admin.conf` indicates the node has already joined.
- This role only has work to do in the `prod` environment where `cp_count = 3`.
