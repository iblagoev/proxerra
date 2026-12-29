variable "proxmox_endpoint" {
  type    = string
  default = "https://10.0.50.3:8006/"
}

variable "proxmox_insecure" {
  description = "Skip Proxmox API certificate verification only when explicitly enabled."
  type        = bool
  default     = false
}

variable "proxmox_node" {
  type    = string
  default = "bgpvep03"
}

variable "proxmox_region" {
  description = "Must match the region in the Proxmox CSI config.yaml secret."
  type        = string
  default     = "orion"
}

variable "boot_datastore" {
  type    = string
  default = "local-lvm"
}

variable "iso_datastore" {
  description = "File storage with ISO content enabled; local-lvm cannot store ISOs."
  type        = string
  default     = "local"
}

variable "services_vnet" {
  description = "SDN VNet ID/bridge, not its display alias. It already assigns VLAN 80."
  type        = string
  default     = "Services"
}

variable "worker4_vm_id" {
  description = "Confirm this VM ID is unused before applying."
  type        = number
  default     = 807

  validation {
    condition     = var.worker4_vm_id >= 100 && floor(var.worker4_vm_id) == var.worker4_vm_id && var.worker4_vm_id != 9999
    error_message = "Choose an integer VM ID >= 100 other than the CSI controller ID 9999."
  }
}

variable "talos_credentials_file" {
  description = "Ignored JSON export of the existing soflab machine_secrets and client_configuration."
  type        = string
  default     = "secrets/soflab-talos.json"
}

variable "worker1_node" {
  description = "Exact Proxmox cluster node name for worker1."
  type        = string
  default     = "bgpvep02"
}

variable "worker2_node" {
  description = "Exact Proxmox cluster node name for worker2."
  type        = string
  default     = "bgpvep02"
}

variable "worker3_node" {
  description = "Proxmox host providing worker3's dedicated GPU and local Jellyfin disk."
  type        = string
  default     = "bgpvep01"
}

variable "worker3_vm_id" {
  type    = number
  default = 806

  validation {
    condition     = var.worker3_vm_id >= 100 && floor(var.worker3_vm_id) == var.worker3_vm_id && !contains([888, 9999, var.worker4_vm_id], var.worker3_vm_id)
    error_message = "Use an integer VM ID >= 100, distinct from worker4 and reserved CSI IDs 888/9999."
  }
}

variable "worker3_mac" {
  description = "Verify this matches the DHCP reservation for 10.0.80.52 before booting."
  type        = string
  default     = "00:50:56:b4:6b:a4"
}

variable "worker3_volume_config_file" {
  description = "Talos UserVolumeConfig maintained in the adjacent Kubernetes GitOps repo."
  type        = string
  default     = "../kube/talos/worker3/jellyfin-local-volume.yaml"
}

variable "worker3_gpu_mapping" {
  description = "Existing Proxmox PCI resource mapping for the dedicated UHD630; grant the Terraform token Mapping.Use."
  type        = string
  default     = "worker3-uhd630"

  validation {
    condition     = length(trimspace(var.worker3_gpu_mapping)) > 0
    error_message = "Set the UHD630 PCI resource mapping name before creating worker3."
  }
}
