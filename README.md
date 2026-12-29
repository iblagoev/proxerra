# Soflab on Proxmox

Terraform manages the seven existing Talos VMs in the `orion` Proxmox cluster.
It reuses the existing cluster credentials and never bootstraps etcd or generates
new cluster secrets. The historical VMware Terraform directory is not part of
this workflow and must remain untouched.

| VM | VMID | Proxmox Host | IP | CPU / RAM / Boot Disk |
| --- | --- | --- | --- | --- |
| talos-cp-1 | 801 | bgpvep02 | 10.0.80.41 | 2 / 8 GiB / 40 GiB |
| talos-cp-2 | 802 | bgpvep03 | 10.0.80.42 | 2 / 8 GiB / 40 GiB |
| talos-cp-3 | 803 | bgpvep01 | 10.0.80.43 | 2 / 8 GiB / 40 GiB |
| worker1 | 804 | bgpvep02 | 10.0.80.50 | 4 / 16 GiB / 100 GiB |
| worker2 | 805 | bgpvep02 | 10.0.80.51 | 4 / 16 GiB / 100 GiB |
| worker3 | 806 | bgpvep01 | 10.0.80.52 | 4 / 16 GiB / 100 GiB |
| worker4 | 807 | bgpvep03 | 10.0.80.53 | 4 / 16 GiB / 100 GiB |

All VMs remain running with autostart enabled. Talos is `v1.14.6`; Kubernetes
is `v1.35.3`. The Talos API VIP is `10.0.80.40`, with Kubernetes at
`https://10.0.80.40:6443`. The `Services` SDN VNet supplies VLAN 80, so NICs
must not also set a VLAN tag. Boot and etcd disks use `local-lvm`.

Worker3 additionally owns an 80 GiB local Jellyfin data disk and the
`worker3-uhd630` PCI resource mapping. Its schematic includes i915; other nodes
use the QEMU guest agent without i915. Its UserVolumeConfig remains in the
adjacent Kubernetes repo at `../kube/talos/worker3/jellyfin-local-volume.yaml`.
Do not detach, resize or reformat its local data disk during configuration cleanup.

## State and Credentials

The local backend remains `state/soflab-proxmox.tfstate`, workspace `default`.
Do not change the backend or workspace as part of routine maintenance. Keep
encrypted off-machine backups of state and credentials. `state/`, `secrets/`,
variable files and saved plans are ignored; `.terraform.lock.hcl` belongs in Git.

`secrets/soflab-talos.json` contains the existing `machine_secrets` and
`client_configuration`. Never commit or print it. The Proxmox API token is supplied
through `PROXMOX_VE_API_TOKEN`, typically with 1Password:

```sh
cd ~/dev/proxerra
terraform workspace show
terraform state list
terraform validate
terraform test
op run -- terraform plan -out=reviewed.tfplan
```

If no shell environment supplies the token reference, use:

```sh
env PROXMOX_VE_API_TOKEN=op://Automations/Proxmox-Terraform/secret \
  op run -- terraform plan -out=reviewed.tfplan
```

Review a full, untargeted plan before applying. Do not apply unexpected VM
replacements, disk changes, shutdowns or Talos configuration changes. A saved
plan may contain secrets; keep it private and do not reuse obsolete migration
plans. Run `terraform init` only for initial setup or an intentional provider
change, not `init -reconfigure` before every plan.

VMs, schematics and ISO resources live in `talos-vms.tf`; worker machine configs
and the permanent metrics patch reference live in `talos.tf`. Inputs are in
`variables.tf`, outputs in `outputs.tf`, backend/providers in `main.tf`, and
provider pins in `versions.tf`. No separate worker or activation files remain.

Resource names and counted instances are retained to preserve state addresses.
Renaming `.tf` files does not rename resources. The old create, maintenance-boot,
activation, cutover-confirmation and quarantine switches have been removed from
configuration and local tfvars. Do not copy those switches back from old backups.

## Talos Configuration and Upgrades

Terraform manages worker configurations using the existing secrets. A change to
`local.talos_version` changes generated configuration, but is not itself a rolling
Talos OS upgrade. Upgrade running nodes deliberately, one at a time, with their
correct Image Factory schematic and verify health before proceeding.

Worker configuration applies use `no_reboot`: changes that require a reboot must
be handled as explicit maintenance, not an automatic restart during a routine apply.

Original worker installation ISOs remain pinned to `v1.13.7` independently of
the installed OS. These are historical installation media, not current-version
recovery images. VMs boot from their installed disks first. Do not boot old media
for recovery or reinstall without preparing the correct current-version image.
Control-plane media remains at `v1.14.2`. Preserving media avoids unnecessary
ISO replacement and CD-ROM updates during cleanup.

Control-plane machine configurations were applied with `talosctl`, not Terraform.
Their private, validated metrics-enabled files are in the control-plane migration
backup directory as `talos-cp-N-proxmox-metrics.yaml`. Terraform manages their VMs;
do not add new configuration-apply resources without reviewing adoption and drift.

The permanent metrics patch is `talos/controlplane-metrics.patch.yaml`. Retain it
in any future control-plane configuration. Before enabling the HTTP etcd metrics
listener, apply the adjacent Kubernetes repo's port-specific firewall rule at
`../kube/talos/controlplane/etcd-metrics-firewall.yaml`. It restricts TCP/2381 to
cluster pod and node addresses without changing the default ingress policy.

Apply the patch using `no-reboot`, then activate the etcd listener by rebooting
one control plane at a time. Talos 1.14.6 does not support restarting its managed
etcd service through the service API. Verify etcd quorum and metrics after each
node returns, and transfer leadership before rebooting the leader. For example:

```sh
talosctl --endpoints 10.0.80.41 --nodes 10.0.80.41 patch machineconfig \
  --mode=no-reboot --patch-file ../kube/talos/controlplane/etcd-metrics-firewall.yaml
talosctl --endpoints 10.0.80.41 --nodes 10.0.80.41 patch machineconfig \
  --mode=no-reboot --patch-file talos/controlplane-metrics.patch.yaml
talosctl --endpoints 10.0.80.42 --nodes 10.0.80.41 reboot --drain --wait
```

Prometheus uses the three explicit control-plane addresses on port 2381. It does
not need etcd client certificates or keys. The complete monitoring procedure is
in `../kube/k8s/observability/README.md`.

Kube-proxy's existing DaemonSet also needs the metrics command flag; updating
Talos configuration alone does not rewrite that bootstrap DaemonSet. The adjacent
Kubernetes repo contains `docs/proxmox/prepare-kube-proxy-metrics-patch.rb`, which
preserves the other arguments and rejects concurrent changes. Its rollout must
allow at most one unavailable pod. Port 10249 is unauthenticated; restrict it to
trusted monitoring/cluster networks and never expose it through ingress.

## Tests

`tests/cluster.tftest.hcl` uses mocked providers and dummy credentials. It checks
seven-node identity, placement, sizing, Secure Boot firmware, worker3's dedicated
GPU/data disk, absence of migration taints and the metrics patch. Tests do not
apply anything to the real cluster. Keep destruction protection and worker disk
ignore rules: Proxmox CSI attaches workload disks outside Terraform ownership.
