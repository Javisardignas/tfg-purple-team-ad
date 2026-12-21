module "nodes" {
  source   = "./modules/vbox_vm"
  for_each = var.vms

  name             = "${var.project_prefix}-${each.key}"
  ostype           = each.value.ostype
  cpus             = each.value.cpus
  memory_mb        = each.value.memory_mb
  hostonly_adapter = var.hostonly_adapter
  intnet_adapters  = each.value.intnet_adapters
  vm_base_folder   = var.vm_base_folder
}