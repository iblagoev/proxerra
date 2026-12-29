output "worker4" {
  value = {
    name        = local.worker4.name
    ip          = local.worker4.ip
    mac         = local.worker4.mac
    vm_id       = var.worker4_vm_id
    node        = var.proxmox_node
    vnet        = var.services_vnet
    provider_id = local.worker4.provider_id
    started     = true
    on_boot     = true
  }
}

output "worker1" {
  value = merge(local.worker1, {
    cpu        = 4
    memory_mib = 16384
    boot_gib   = 100
    started    = true
    on_boot    = true
  })
}

output "worker2" {
  value = merge(local.worker2, {
    cpu        = 4
    memory_mib = 16384
    boot_gib   = 100
    started    = true
    on_boot    = true
  })
}

output "worker3" {
  value = {
    name             = local.worker3.name
    ip               = local.worker3.ip
    mac              = var.worker3_mac
    vm_id            = var.worker3_vm_id
    node             = var.worker3_node
    provider_id      = local.worker3.provider_id
    data_disk_serial = local.worker3.data_serial
    gpu_mapping      = var.worker3_gpu_mapping
    started          = true
    on_boot          = true
  }
}

output "controlplane_replacements" {
  value = {
    for name, node in local.controlplane_replacements : name => merge(node, {
      cpu         = 2
      memory_mib  = 8192
      boot_gib    = 40
      started     = true
      on_boot     = true
      provider_id = "proxmox://${var.proxmox_region}/${node.vm_id}"
    })
  }
}
