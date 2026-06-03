# Role: containerd

Installs containerd from the Docker apt repository and configures it as the container runtime for Kubernetes.

## Tasks

| Task | Description |
|---|---|
| Create keyrings directory | Ensures `/etc/apt/keyrings/` exists |
| Download Docker GPG key | Fetches key to `/etc/apt/keyrings/docker.asc` |
| Add Docker apt repository | Adds repo with `signed-by` pointing to the keyring |
| Install containerd | Installs `containerd.io` package |
| Create containerd config directory | Ensures `/etc/containerd/` exists |
| Generate default containerd config | Runs `containerd config default` and captures output |
| Write containerd config from defaults | Writes the full default config to `/etc/containerd/config.toml` |
| Enable SystemdCgroup | Patches `SystemdCgroup = false` → `true` in the config |
| Enable and start containerd | Ensures containerd service is enabled and running |
| Flush handlers | Restarts containerd immediately so kubeadm finds a ready CRI socket |

## Handler

| Handler | Trigger | Action |
|---|---|---|
| Restart containerd | config.toml changed | `systemctl restart containerd` |

`meta: flush_handlers` is called at the end of the role to force the restart before the `kubernetes` role runs — kubeadm preflight checks will fail if containerd is not fully configured at that point.

## Why `containerd config default` instead of a template

Writing a minimal `config.toml` by hand risks omitting sections that containerd requires, resulting in `unknown service runtime.v1.RuntimeService` errors from kubeadm. Generating the full default config and patching only the one required setting (`SystemdCgroup = true`) is more resilient across containerd versions.

## Variables

| Variable | Set in | Description |
|---|---|---|
| `ansible_facts['distribution_release']` | Gathered automatically | Used to select the correct Docker apt repo codename |

## Notes

- The Docker GPG key is stored in `/etc/apt/keyrings/docker.asc` and referenced with `signed-by=` in the repo definition — the modern Ubuntu approach replacing the deprecated `apt_key` module.
- `SystemdCgroup = true` is required when kubelet uses the systemd cgroup driver (which it does by default on Ubuntu 22.04).
