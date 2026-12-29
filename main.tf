terraform {
  backend "local" {
    path          = "state/soflab-proxmox.tfstate"
    workspace_dir = "state/workspaces"
  }
}

provider "proxmox" {
  endpoint = var.proxmox_endpoint
  insecure = var.proxmox_insecure
  # Authentication comes from PROXMOX_VE_API_TOKEN.
}

provider "talos" {}
