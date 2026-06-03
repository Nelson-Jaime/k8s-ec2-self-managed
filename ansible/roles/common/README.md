# Role: common

Applies OS-level prerequisites required on every Kubernetes node before any cluster tooling is installed.

## Tasks

| Task | Description |
|---|---|
| Check swap status | Reads `swapon --show` to detect active swap |
| Disable swap | Runs `swapoff -a` only when swap is active (idempotent) |
| Remove swap from fstab | Comments out swap entries so they do not re-enable on reboot |
| Load kernel modules | Loads `overlay` and `br_netfilter` immediately via `modprobe` |
| Persist kernel modules | Writes `/etc/modules-load.d/k8s.conf` so modules load on boot |
| Set sysctl parameters | Enables bridge netfilter and IP forwarding — required for pod networking |
| Install common packages | Installs `apt-transport-https`, `ca-certificates`, `curl`, `gnupg`, `lsb-release` |

## sysctl values set

| Key | Value | Why |
|---|---|---|
| `net.bridge.bridge-nf-call-iptables` | `1` | Allows iptables to see bridged traffic (pod networking) |
| `net.bridge.bridge-nf-call-ip6tables` | `1` | Same for IPv6 |
| `net.ipv4.ip_forward` | `1` | Enables IP routing between pods and the host |

## Variables

None. This role has no configurable variables.

## Notes

- The swap check uses `failed_when: false` so the task succeeds even if no swap is configured.
- `br_netfilter` depends on the `overlay` module being loaded first — the task loop preserves this order.
- This role must run before `containerd` and `kubernetes`.
