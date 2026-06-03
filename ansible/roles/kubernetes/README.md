# Role: kubernetes

Installs kubeadm, kubelet, and kubectl from the official Kubernetes apt repository and pins them at the configured minor version.

## Tasks

| Task | Description |
|---|---|
| Create keyrings directory | Ensures `/etc/apt/keyrings/` exists |
| Download Kubernetes GPG key | Fetches signing key for the `k8s_version` repo |
| Add Kubernetes apt repository | Adds `pkgs.k8s.io` repo for the configured minor version |
| Install kubeadm, kubelet, kubectl | Installs all three packages |
| Hold versions | Marks packages as held (`apt-mark hold`) to prevent unintended upgrades |
| Enable kubelet | Enables the kubelet systemd unit — kubeadm will start it after init/join |

## Variables

| Variable | Default | Description |
|---|---|---|
| `k8s_version` | `1.30` | Kubernetes minor version — controls the apt repo URL |

Set in `group_vars/all.yml`. To upgrade the cluster, change this value and re-run the role (after draining nodes).

## Notes

- The apt repository URL is version-scoped (`/stable:/v1.30/`) — pinning to a minor version prevents the repo from silently pulling in the next minor release.
- Packages are held at their installed patch version. To upgrade to a new patch, unhold, upgrade, and re-hold.
- kubelet is enabled but not started here — `kubeadm init` or `kubeadm join` starts it as part of the bootstrap process.
- `kubernetesVersion` is intentionally omitted from the kubeadm config template — kubeadm auto-detects the version from the installed kubelet binary, avoiding patch-version mismatch errors.
