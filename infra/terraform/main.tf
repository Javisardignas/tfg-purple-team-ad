# Orquestador raiz
# Recorre las 5 entradas de var.vms y crea una instancia del modulo vbox_vm por cada una
# (en paralelo). Si manana cambias algo en ./modules/vbox_vm, se aplica a las 5 VMs a la vez.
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