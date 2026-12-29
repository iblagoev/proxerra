locals {
  controlplane_metrics_patch = yamldecode(file("${path.module}/talos/controlplane-metrics.patch.yaml"))
  # Reuse the existing cluster credentials; never generate replacement secrets.
  talos_credentials = sensitive(jsondecode(file(pathexpand(var.talos_credentials_file))))
}

data "talos_machine_configuration" "worker1" {
  count              = 1
  cluster_name       = local.talos_cluster_name
  cluster_endpoint   = local.talos_cluster_endpoint
  machine_type       = "worker"
  machine_secrets    = local.talos_credentials.machine_secrets
  talos_version      = local.talos_config_version
  kubernetes_version = local.kubernetes_version

  config_patches = [
    yamlencode({
      machine = {
        install = {
          disk  = "/dev/sda"
          image = "factory.talos.dev/metal-installer-secureboot/${talos_image_factory_schematic.proxmox.id}:${local.talos_version}"
          wipe  = false
        }
        network = {
          interfaces = [{
            deviceSelector = { hardwareAddr = local.worker1.mac }
            dhcp           = true
          }]
        }
        nodeLabels = {
          "soflab.io/hypervisor"          = "proxmox"
          "topology.kubernetes.io/region" = var.proxmox_region
          "topology.kubernetes.io/zone"   = var.worker1_node
        }
        kubelet = {
          extraArgs = { "provider-id" = local.worker1.provider_id }
        }
      }
      cluster = {
        externalCloudProvider = { enabled = false }
        network               = { cni = { name = "flannel" } }
      }
    }),
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "HostnameConfig"
      auto       = "off"
      hostname   = "worker1"
    })
  ]
}
resource "talos_machine_configuration_apply" "worker1" {
  count                       = 1
  depends_on                  = [proxmox_virtual_environment_vm.worker["worker1"]]
  client_configuration        = local.talos_credentials.client_configuration
  machine_configuration_input = data.talos_machine_configuration.worker1[0].machine_configuration
  node                        = local.worker1.ip
  endpoint                    = local.worker1.ip
  apply_mode                  = "no_reboot"

  timeouts = {
    create = "15m"
    update = "15m"
  }
}
data "talos_machine_configuration" "worker2" {
  count              = 1
  cluster_name       = local.talos_cluster_name
  cluster_endpoint   = local.talos_cluster_endpoint
  machine_type       = "worker"
  machine_secrets    = local.talos_credentials.machine_secrets
  talos_version      = local.talos_config_version
  kubernetes_version = local.kubernetes_version

  config_patches = [
    yamlencode({
      machine = {
        install = {
          disk  = "/dev/sda"
          image = "factory.talos.dev/metal-installer-secureboot/${talos_image_factory_schematic.proxmox.id}:${local.talos_version}"
          wipe  = false
        }
        network = {
          interfaces = [{
            deviceSelector = { hardwareAddr = local.worker2.mac }
            dhcp           = true
          }]
        }
        nodeLabels = {
          "soflab.io/hypervisor"          = "proxmox"
          "topology.kubernetes.io/region" = var.proxmox_region
          "topology.kubernetes.io/zone"   = var.worker2_node
        }
        kubelet = {
          extraArgs = { "provider-id" = local.worker2.provider_id }
        }
      }
      cluster = {
        externalCloudProvider = { enabled = false }
        network               = { cni = { name = "flannel" } }
      }
    }),
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "HostnameConfig"
      auto       = "off"
      hostname   = "worker2"
    })
  ]
}
resource "talos_machine_configuration_apply" "worker2" {
  count                       = 1
  depends_on                  = [proxmox_virtual_environment_vm.worker["worker2"]]
  client_configuration        = local.talos_credentials.client_configuration
  machine_configuration_input = data.talos_machine_configuration.worker2[0].machine_configuration
  node                        = local.worker2.ip
  endpoint                    = local.worker2.ip
  apply_mode                  = "no_reboot"

  timeouts = {
    create = "15m"
    update = "15m"
  }
}
data "talos_machine_configuration" "worker3" {
  count              = 1
  cluster_name       = local.talos_cluster_name
  cluster_endpoint   = local.talos_cluster_endpoint
  machine_type       = "worker"
  machine_secrets    = local.talos_credentials.machine_secrets
  talos_version      = local.talos_config_version
  kubernetes_version = local.kubernetes_version

  config_patches = [
    yamlencode({
      machine = {
        install = {
          disk  = "/dev/sda"
          image = "factory.talos.dev/metal-installer-secureboot/${talos_image_factory_schematic.worker3[0].id}:${local.talos_version}"
          wipe  = false
        }
        network = {
          interfaces = [{
            deviceSelector = { hardwareAddr = var.worker3_mac }
            dhcp           = true
          }]
        }
        nodeLabels = {
          "soflab.io/hypervisor"          = "proxmox"
          "soflab.io/intel-gpu"           = "true"
          "topology.kubernetes.io/region" = var.proxmox_region
          "topology.kubernetes.io/zone"   = var.worker3_node
        }
        kubelet = {
          extraArgs = { "provider-id" = local.worker3.provider_id }
        }
        kernel = {
          modules = [{ name = "i915" }]
        }
      }
      cluster = {
        externalCloudProvider = { enabled = false }
        network               = { cni = { name = "flannel" } }
      }
    }),
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "HostnameConfig"
      auto       = "off"
      hostname   = local.worker3.name
    }),
    file(pathexpand(var.worker3_volume_config_file))
  ]
}
resource "talos_machine_configuration_apply" "worker3" {
  count                       = 1
  depends_on                  = [proxmox_virtual_environment_vm.worker["worker3"]]
  client_configuration        = local.talos_credentials.client_configuration
  machine_configuration_input = data.talos_machine_configuration.worker3[0].machine_configuration
  node                        = local.worker3.ip
  endpoint                    = local.worker3.ip
  apply_mode                  = "no_reboot"
  timeouts = {
    create = "15m"
    update = "15m"
  }
}
data "talos_machine_configuration" "worker4" {
  count = 1

  cluster_name       = local.talos_cluster_name
  cluster_endpoint   = local.talos_cluster_endpoint
  machine_type       = "worker"
  machine_secrets    = local.talos_credentials.machine_secrets
  talos_version      = local.talos_config_version
  kubernetes_version = local.kubernetes_version

  config_patches = [
    yamlencode({
      machine = {
        install = {
          disk  = "/dev/sda"
          image = "factory.talos.dev/metal-installer-secureboot/${talos_image_factory_schematic.proxmox.id}:${local.talos_version}"
          wipe  = false
        }
        network = {
          interfaces = [{
            deviceSelector = { hardwareAddr = local.worker4.mac }
            dhcp           = true
          }]
        }
        nodeLabels = {
          "soflab.io/hypervisor"          = "proxmox"
          "topology.kubernetes.io/region" = var.proxmox_region
          "topology.kubernetes.io/zone"   = var.proxmox_node
        }
        kubelet = {
          extraArgs = { "provider-id" = local.worker4.provider_id }
        }
      }
      cluster = {
        # Provider identity and topology are managed explicitly, without a CCM.
        externalCloudProvider = { enabled = false }
        network               = { cni = { name = "flannel" } }
      }
    }),
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "HostnameConfig"
      auto       = "off"
      hostname   = local.worker4.name
    })
  ]
}
resource "talos_machine_configuration_apply" "worker4" {
  count      = 1
  depends_on = [proxmox_virtual_environment_vm.worker["worker4"]]

  client_configuration        = local.talos_credentials.client_configuration
  machine_configuration_input = data.talos_machine_configuration.worker4[0].machine_configuration
  node                        = local.worker4.ip
  endpoint                    = local.worker4.ip
  apply_mode                  = "no_reboot"

  timeouts = {
    create = "15m"
    update = "15m"
  }
}
