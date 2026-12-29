locals {
  talos_version        = "v1.14.6"
  talos_config_version = "v1.13.0"
  # Installed OS upgrades do not require replacing the original installation ISOs.
  worker_boot_iso_version = "v1.13.7"
  kubernetes_version      = "v1.35.3"
  talos_cluster_name      = "soflab"
  talos_cluster_endpoint  = "https://10.0.80.40:6443"
}

resource "talos_image_factory_schematic" "proxmox" {
  schematic = yamlencode({
    customization = {
      systemExtensions = {
        officialExtensions = ["siderolabs/qemu-guest-agent"]
      }
    }
  })
}

resource "talos_image_factory_schematic" "worker3" {
  count = 1
  schematic = yamlencode({
    customization = {
      extraKernelArgs = ["talos.dashboard.disabled=1"]
      systemExtensions = {
        officialExtensions = ["siderolabs/qemu-guest-agent", "siderolabs/i915"]
      }
    }
  })
}
