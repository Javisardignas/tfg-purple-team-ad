resource "terraform_data" "vm" {
  input = {
    name             = var.name
    ostype           = var.ostype
    cpus             = var.cpus
    memory_mb        = var.memory_mb
    hostonly_adapter = var.hostonly_adapter
    intnet_adapters  = var.intnet_adapters
    vm_base_folder   = var.vm_base_folder
  }

  provisioner "local-exec" {
    interpreter = ["PowerShell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File"]
    command     = "${path.module}/scripts/create-vm.ps1"
    environment = {
      VM_NAME          = self.input.name
      VM_OSTYPE        = self.input.ostype
      VM_CPUS          = tostring(self.input.cpus)
      VM_MEMORY_MB     = tostring(self.input.memory_mb)
      HOSTONLY_ADAPTER = self.input.hostonly_adapter
      INTNETS_JSON     = jsonencode(self.input.intnet_adapters)
      VM_BASE_FOLDER   = self.input.vm_base_folder
    }
  }

  provisioner "local-exec" {
    when        = destroy
    interpreter = ["PowerShell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File"]
    command     = "${path.module}/scripts/destroy-vm.ps1"
    environment = {
      VM_NAME = self.input.name
    }
  }
}