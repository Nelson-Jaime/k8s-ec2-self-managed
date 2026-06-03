# Role: calico

Installs Calico CNI using the tigera-operator pattern. Deploys the operator first, then applies an `Installation` custom resource to configure pod networking.

Runs only on the `[control_plane_init]` host — all kubectl commands run there using `/etc/kubernetes/admin.conf`.

## Tasks

| Task | Description |
|---|---|
| Download Calico operator manifest | Fetches `tigera-operator.yaml` from GitHub to `/tmp/` |
| Apply Calico operator | `kubectl apply --server-side --force-conflicts` — server-side required because the manifest exceeds the 262144-byte client-side annotation limit |
| Write Calico custom resources | Templates `calico-custom-resources.yaml` with the configured pod CIDR |
| Wait for tigera-operator Deployment | Polls `kubectl rollout status deployment/tigera-operator` until ready |
| Wait for Installation CRD | Polls until `installations.operator.tigera.io` CRD exists |
| Apply Calico custom resources | Creates the `Installation` and `APIServer` objects |
| Wait for calico-node DaemonSet | Polls `kubectl rollout status daemonset/calico-node` with a 300s timeout |

## Templates

### `calico-custom-resources.yaml.j2`

```yaml
apiVersion: operator.tigera.io/v1
kind: Installation
metadata:
  name: default
spec:
  calicoNetwork:
    ipPools:
    - blockSize: 26
      cidr: "{{ pod_cidr }}"
      encapsulation: VXLANCrossSubnet
      natOutgoing: Enabled
      nodeSelector: all()
---
apiVersion: operator.tigera.io/v1
kind: APIServer
metadata:
  name: default
spec: {}
```

`VXLANCrossSubnet` encapsulation works efficiently in AWS — VXLAN only when crossing subnets, direct routing within the same subnet.

## Variables

| Variable | Default | Description |
|---|---|---|
| `calico_version` | `v3.27.0` | Calico release tag — controls the manifest URL |
| `pod_cidr` | `192.168.0.0/16` | Pod network CIDR — must not overlap VPC or service CIDRs |

Both set in `group_vars/all.yml`.

## Architecture

```
tigera-operator (Deployment, namespace: tigera-operator)
    watches Installation CR
        creates and manages:
            calico-node        (DaemonSet, namespace: calico-system)
            calico-typha       (Deployment — API server proxy for scale)
            calico-kube-controllers
            calico-apiserver   (extends k8s API with Calico NetworkPolicy types)
            csi-node-driver
```

## Notes

- `--server-side --force-conflicts` is required on subsequent runs because the initial client-side apply (if it ever ran) creates a conflicting field manager entry. `--force-conflicts` takes ownership of those fields.
- The role waits for the tigera-operator Deployment before applying the `Installation` CR — applying the CR before the controller is ready produces a silent no-op.
- To upgrade Calico: change `calico_version` in `group_vars/all.yml` and re-run the playbook. The operator handles the rollout.
