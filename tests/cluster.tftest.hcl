mock_provider "proxmox" {
  mock_resource "proxmox_download_file" {
    defaults = {
      id = "local:iso/mock-talos-secureboot.iso"
    }
  }
}
mock_provider "talos" {
  mock_resource "talos_image_factory_schematic" {
    defaults = {
      id = "0000000000000000000000000000000000000000000000000000000000000000"
    }
  }
  mock_data "talos_machine_configuration" {
    defaults = {
      machine_configuration = "mock-only"
    }
  }
}

variables {
  talos_credentials_file     = "tests/fixtures/credentials.json"
  worker3_volume_config_file = "tests/fixtures/jellyfin-local-volume.yaml"
}

run "permanent_cluster" {
  command = apply

  assert {
    condition     = alltrue([for cfg in [talos_machine_configuration_apply.worker1[0], talos_machine_configuration_apply.worker2[0], talos_machine_configuration_apply.worker3[0], talos_machine_configuration_apply.worker4[0]] : cfg.apply_mode == "no_reboot"])
    error_message = "Routine worker configuration reconciliation must not reboot nodes."
  }
  assert {
    condition     = length(proxmox_virtual_environment_vm.controlplane) == 3 && [for vm in proxmox_virtual_environment_vm.worker : vm.vm_id] == [804, 805, 806, 807]
    error_message = "Manage all three control planes and four workers at their existing resource addresses."
  }
  assert {
    condition     = alltrue([for vm in concat(values(proxmox_virtual_environment_vm.controlplane), values(proxmox_virtual_environment_vm.worker)) : vm.started && vm.on_boot && vm.bios == "ovmf" && vm.efi_disk[0].type == "4m" && !vm.efi_disk[0].pre_enrolled_keys && vm.network_device[0].bridge == "Services"])
    error_message = "All seven VMs must remain running with autostart and persistent Secure Boot firmware on Services."
  }
  assert {
    condition     = proxmox_virtual_environment_vm.controlplane["talos-cp-1"].node_name == "bgpvep02" && proxmox_virtual_environment_vm.controlplane["talos-cp-2"].node_name == "bgpvep03" && proxmox_virtual_environment_vm.controlplane["talos-cp-3"].node_name == "bgpvep01" && toset([for vm in proxmox_virtual_environment_vm.controlplane : vm.vm_id]) == toset([801, 802, 803])
    error_message = "Spread CPs across the confirmed hosts with VMIDs 801, 802 and 803."
  }
  assert {
    condition     = alltrue([for vm in proxmox_virtual_environment_vm.controlplane : vm.cpu[0].cores == 2 && vm.memory[0].dedicated == 8192 && vm.memory[0].floating == 0 && vm.disk[0].size == 40 && vm.disk[0].datastore_id == "local-lvm"])
    error_message = "Control planes require 2 CPUs, 8GiB RAM and 40GiB local disks."
  }
  assert {
    condition     = alltrue([for vm in values(proxmox_virtual_environment_vm.worker) : vm.cpu[0].cores == 4 && vm.memory[0].dedicated == 16384 && vm.memory[0].floating == 0 && vm.disk[0].size == 100])
    error_message = "Workers require 4 CPUs, 16GiB RAM and 100GiB boot disks."
  }
  assert {
    condition     = proxmox_virtual_environment_vm.worker["worker1"].vm_id == 804 && proxmox_virtual_environment_vm.worker["worker2"].vm_id == 805 && proxmox_virtual_environment_vm.worker["worker3"].vm_id == 806 && proxmox_virtual_environment_vm.worker["worker1"].network_device[0].mac_address == "00:50:56:b4:80:50" && proxmox_virtual_environment_vm.worker["worker2"].network_device[0].mac_address == "00:50:56:b4:80:51"
    error_message = "Preserve worker VMIDs and DHCP identities."
  }
  assert {
    condition     = length([for disk in proxmox_virtual_environment_vm.worker["worker3"].disk : disk if disk.interface == "scsi1" && disk.size == 80 && disk.serial == "jellyfin806"]) == 1 && proxmox_virtual_environment_vm.worker["worker3"].hostpci[0].mapping == "worker3-uhd630" && !proxmox_virtual_environment_vm.worker["worker3"].hostpci[0].rombar && !proxmox_virtual_environment_vm.worker["worker3"].hostpci[0].xvga
    error_message = "Preserve worker3's dedicated 80GiB Jellyfin disk and headless UHD630 mapping."
  }
  assert {
    condition     = toset(yamldecode(talos_image_factory_schematic.worker3[0].schematic).customization.systemExtensions.officialExtensions) == toset(["siderolabs/qemu-guest-agent", "siderolabs/i915"]) && !contains(yamldecode(talos_image_factory_schematic.proxmox.schematic).customization.systemExtensions.officialExtensions, "siderolabs/i915")
    error_message = "Only worker3 needs the i915 extension."
  }
  assert {
    condition     = contains(yamldecode(talos_image_factory_schematic.worker3[0].schematic).customization.extraKernelArgs, "talos.dashboard.disabled=1")
    error_message = "Keep worker3's console dashboard disabled to prevent its one-core CPU load."
  }
  assert {
    condition     = yamldecode(file(var.worker3_volume_config_file)).provisioning.diskSelector.match == "!system_disk && '/dev/disk/by-id/scsi-0QEMU_QEMU_HARDDISK_drive-scsi1' in disk.symlinks && disk.size == 80u * GiB"
    error_message = "The volume selector must exclude the system disk and select only worker3's dedicated 80GiB scsi1 disk."
  }
  assert {
    condition     = alltrue([for cfg in [data.talos_machine_configuration.worker1[0], data.talos_machine_configuration.worker2[0], data.talos_machine_configuration.worker3[0], data.talos_machine_configuration.worker4[0]] : !contains(keys(nonsensitive(yamldecode(cfg.config_patches[0])).machine.kubelet.extraArgs), "register-with-taints") && !nonsensitive(yamldecode(cfg.config_patches[0])).cluster.externalCloudProvider.enabled])
    error_message = "Worker configs must contain no migration taints or external cloud provider."
  }
  assert {
    condition     = local.talos_version == "v1.14.6" && local.kubernetes_version == "v1.35.3" && local.talos_cluster_endpoint == "https://10.0.80.40:6443" && local.talos_config_version == "v1.13.0"
    error_message = "Preserve installed versions, the VIP and machine configuration contract."
  }
  assert {
    condition     = local.controlplane_metrics_patch.cluster.etcd.extraArgs["listen-metrics-urls"] == "http://0.0.0.0:2381" && local.controlplane_metrics_patch.cluster.controllerManager.extraArgs["bind-address"] == "0.0.0.0" && local.controlplane_metrics_patch.cluster.scheduler.extraArgs["bind-address"] == "0.0.0.0" && local.controlplane_metrics_patch.cluster.proxy.extraArgs["metrics-bind-address"] == "0.0.0.0:10249"
    error_message = "Retain the fixed control-plane and kube-proxy metrics listeners."
  }
}

run "reject_reserved_worker_id" {
  command = plan
  variables {
    worker3_vm_id = 9999
  }
  expect_failures = [var.worker3_vm_id]
}
