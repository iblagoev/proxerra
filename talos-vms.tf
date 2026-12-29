locals {
  # Append new VMs at the end. Row order assigns VMIDs; names key Terraform state.
  first_vmid = 801
  inventory = [
    { name = "talos-cp-1", node = "bgpvep02", ip = "10.0.80.41", mac = "00:50:56:b4:80:41" },
    { name = "talos-cp-2", node = "bgpvep03", ip = "10.0.80.42", mac = "00:50:56:b4:80:42" },
    { name = "talos-cp-3", node = "bgpvep01", ip = "10.0.80.43", mac = "00:50:56:b4:80:43" },
    { name = "worker1", node = var.worker1_node, ip = "10.0.80.50", mac = "00:50:56:b4:80:50" },
    { name = "worker2", node = var.worker2_node, ip = "10.0.80.51", mac = "00:50:56:b4:80:51" },
    { name = "worker3", node = var.worker3_node, ip = "10.0.80.52", mac = var.worker3_mac },
    { name = "worker4", node = var.proxmox_node, ip = "10.0.80.53", mac = "00:50:56:b4:6b:a5" },
  ]

  vms = { for i, vm in local.inventory : vm.name => merge(vm, {
    vm_id       = local.first_vmid + i
    provider_id = "proxmox://${var.proxmox_region}/${local.first_vmid + i}"
  }) }
  workers = { for name, vm in local.vms : name => vm if startswith(name, "worker") }
  controlplane_replacements = { for name, vm in local.vms : name => {
    node  = vm.node
    ip    = vm.ip
    mac   = vm.mac
    vm_id = vm.vm_id
  } if startswith(name, "talos-cp-") }

  # Existing Talos configuration and output references.
  worker1 = local.workers.worker1
  worker2 = local.workers.worker2
  worker3  = merge(local.workers.worker3, { data_serial = "jellyfin806", data_gib = 80 })
  worker4  = local.workers.worker4
}

# Control planes track their disks; workers allow CSI to hot-plug workload disks.
resource "proxmox_virtual_environment_vm" "controlplane" {
  for_each      = local.controlplane_replacements
  name          = each.key
  description   = "Migrated Talos control plane; local boot/etcd disk managed by Terraform."
  node_name     = each.value.node
  vm_id         = each.value.vm_id
  tags          = ["terraform", "talos", "controlplane"]
  started       = true
  on_boot       = true
  bios          = "ovmf"
  machine       = "q35"
  scsi_hardware = "virtio-scsi-single"
  boot_order    = ["scsi0"]

  cpu {
    cores = 2
    type  = "host"
  }
  memory {
    dedicated = 8192
    floating  = 0
  }
  agent {
    enabled = true
    wait_for_ip {
      disabled = true
    }
  }
  operating_system {
    type = "l26"
  }
  efi_disk {
    datastore_id = var.boot_datastore
    type         = "4m"
    # Talos enrolls its Secure Boot signing key on the first ISO boot.
    pre_enrolled_keys = false
  }
  disk {
    datastore_id = var.boot_datastore
    interface    = "scsi0"
    size         = 40
    serial       = "cp${each.value.vm_id}boot"
    file_format  = "raw"
    iothread     = true
    discard      = "on"
    ssd          = true
  }
  network_device {
    bridge      = var.services_vnet
    model       = "virtio"
    mac_address = each.value.mac
  }
  serial_device {}

  lifecycle {
    prevent_destroy = true
    precondition {
      condition     = !contains([888, 9999], each.value.vm_id)
      error_message = "VMID reserved for CSI."
    }
  }
}

resource "proxmox_virtual_environment_vm" "worker" {
  for_each = local.workers
  name     = each.key
  description = lookup({
    worker3 = "Talos worker3; local Jellyfin data disk and dedicated UHD630 passthrough."
    worker4 = "Talos worker4; boot disk managed by Terraform, workload disks by CSI."
  }, each.key, "Talos worker; boot disk managed by Terraform, workload disks by CSI.")
  node_name     = each.value.node
  vm_id         = each.value.vm_id
  tags          = ["terraform", "talos", "worker"]
  started       = true
  on_boot       = true
  bios          = "ovmf"
  machine       = "q35"
  scsi_hardware = "virtio-scsi-single"
  boot_order    = each.key == "worker3" ? ["scsi0", "ide2"] : ["scsi0"]

  cpu {
    cores = 4
    type  = each.key == "worker4" ? "x86-64-v2-AES" : "host"
  }
  memory {
    dedicated = 16384
    floating  = 0
  }
  agent {
    enabled = true
    wait_for_ip {
      disabled = true
    }
  }
  operating_system {
    type = "l26"
  }
  efi_disk {
    datastore_id      = var.boot_datastore
    type              = "4m"
    pre_enrolled_keys = false
  }
  disk {
    datastore_id = var.boot_datastore
    interface    = "scsi0"
    size         = 100
    serial       = each.key == "worker4" ? null : "${each.key}boot${each.value.vm_id}"
    file_format  = "raw"
    iothread     = true
    discard      = "on"
    ssd          = true
  }

  dynamic "disk" {
    for_each = each.key == "worker3" ? [local.worker3] : []
    content {
      datastore_id = var.boot_datastore
      interface    = "scsi1"
      size         = local.worker3.data_gib
      serial       = local.worker3.data_serial
      file_format  = "raw"
      iothread     = true
      discard      = "on"
      ssd          = true
    }
  }

  dynamic "hostpci" {
    for_each = each.key == "worker3" ? [var.worker3_gpu_mapping] : []
    content {
      device  = "hostpci0"
      mapping = hostpci.value
      pcie    = true
      xvga    = false
      # Headless transcoding does not need the integrated GPU's firmware ROM.
      rombar = false
    }
  }

  network_device {
    bridge      = var.services_vnet
    model       = "virtio"
    mac_address = each.value.mac
  }
  serial_device {}

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [disk]
    precondition {
      condition = !contains([888, 9999], each.value.vm_id) && each.value.vm_id == lookup({
        worker3 = var.worker3_vm_id
        worker4 = var.worker4_vm_id
      }, each.key, each.value.vm_id)
      error_message = "Check inventory order: reserved VMID or worker ID mismatch."
    }
  }
}
