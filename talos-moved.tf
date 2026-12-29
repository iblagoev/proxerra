moved {
  from = proxmox_virtual_environment_vm.worker12["worker1"]
  to   = proxmox_virtual_environment_vm.worker["worker1"]
}

moved {
  from = proxmox_virtual_environment_vm.worker12["worker2"]
  to   = proxmox_virtual_environment_vm.worker["worker2"]
}

moved {
  from = proxmox_virtual_environment_vm.worker3[0]
  to   = proxmox_virtual_environment_vm.worker["worker3"]
}

moved {
  from = proxmox_virtual_environment_vm.worker4
  to   = proxmox_virtual_environment_vm.worker["worker4"]
}
