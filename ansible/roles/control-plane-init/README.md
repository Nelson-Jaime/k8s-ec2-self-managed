# Role: control-plane-init

Initializes the first Kubernetes control plane node using `kubeadm init`, fetches the kubeconfig locally, and distributes join tokens to all other nodes as Ansible facts.

Runs only on hosts in the `[control_plane_init]` inventory group (always a single host).

## Tasks

| Task | Description |
|---|---|
| Check if cluster is already initialized | Stats `/etc/kubernetes/admin.conf` — skips init if it exists |
| Write kubeadm config | Templates `kubeadm-config.yaml` to `/tmp/` on the remote host |
| Initialize the control plane | Runs `kubeadm init --config ... --upload-certs` |
| Create .kube directory | Creates `/home/ubuntu/.kube/` with correct ownership |
| Copy admin.conf | Copies kubeconfig for the `ubuntu` user on the CP node |
| Fetch kubeconfig locally | Downloads `admin.conf` to `~/.kube/config-<cluster_name>` on the controller |
| Create bootstrap token | Runs `kubeadm token create --ttl 2h --print-join-command` |
| Upload certificates | Runs `kubeadm init phase upload-certs --upload-certs` to get a fresh certificate key |
| Set join facts | Distributes `worker_join_command` and `cp_certificate_key` to all hosts via `delegate_facts` |

## Templates

### `kubeadm-config.yaml.j2`

```yaml
apiVersion: kubeadm.k8s.io/v1beta3
kind: ClusterConfiguration
clusterName: "{{ cluster_name }}"
controlPlaneEndpoint: "{{ nlb_dns_name }}:6443"
apiServer:
  certSANs:
    - "{{ nlb_dns_name }}"
    - "{{ ansible_default_ipv4.address }}"
    - "127.0.0.1"
networking:
  podSubnet: "{{ pod_cidr }}"
  serviceSubnet: "{{ service_cidr }}"
---
apiVersion: kubelet.config.k8s.io/v1beta1
kind: KubeletConfiguration
cgroupDriver: systemd
```

`certSANs` includes the NLB DNS name so that kubectl connections through the load balancer pass TLS validation.
`kubernetesVersion` is omitted — kubeadm detects it from the installed kubelet binary.

## Variables

| Variable | Source | Description |
|---|---|---|
| `cluster_name` | `group_vars/<env>.yml` or `inventories/<env>/hosts.ini [all:vars]` | Used in kubeadm config and kubeconfig filename |
| `nlb_dns_name` | `inventories/<env>/hosts.ini [all:vars]` | NLB DNS — set as `controlPlaneEndpoint` and in certSANs |
| `pod_cidr` | `group_vars/all.yml` | Pod network CIDR |
| `service_cidr` | `group_vars/all.yml` | Service network CIDR |

## Facts set for downstream roles

| Fact | Description |
|---|---|
| `worker_join_command` | Full `kubeadm join` command with token and CA hash |
| `cp_certificate_key` | Certificate key for joining additional control plane nodes |

Both facts are delegated to all hosts in `groups['all']` so `control-plane-join` and `worker` roles can use them without re-querying the CP node.

## Notes

- The role is idempotent — if `admin.conf` already exists, init is skipped but tokens are always regenerated (they expire in 2h).
- `stdout_lines | last` is used to extract the certificate key — safer than `tail -1` via shell, works consistently regardless of trailing newlines.
- The kubeconfig is fetched with `flat: true` so it lands directly at `~/.kube/config-<env>` rather than in a nested directory.
