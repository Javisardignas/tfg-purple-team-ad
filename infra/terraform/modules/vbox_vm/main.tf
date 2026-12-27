# Valores de configuracion de la VM centralizados en un local para no duplicarlos
# entre "input" y "triggers_replace" (asi solo editas en un sitio si se añade un campo).
locals {
  vm_spec = {
    name             = var.name
    ostype           = var.ostype
    cpus             = var.cpus
    memory_mb        = var.memory_mb
    hostonly_adapter = var.hostonly_adapter
    intnet_adapters  = var.intnet_adapters
    vm_base_folder   = var.vm_base_folder
  }
}

# Recurso central del modulo hijo (ciclo de vida de 1 VM en VirtualBox)
# Usa terraform_data en lugar de providers comunitarios (terra-farm / eran132 descartados).
resource "terraform_data" "vm" {
  # Guarda una copia de los parametros en terraform.tfstate para que sigan disponibles
  # al destruir o reemplazar la VM mediante self.input.*
  input = local.vm_spec

  # Si cambia cualquiera de estos parametros en terraform.tfvars, Terraform marca la VM
  # para reemplazo (-/+): ejecuta destroy-vm.ps1 y luego create-vm.ps1.
  # (Sin este bloque, cambiar "input" solo actualiza el estado sin tocar la VM real.)
  triggers_replace = local.vm_spec

  # Provisioner de CREACION (se ejecuta en "terraform apply" al crear o reemplazar la VM).
  # Pasa los valores por variables de entorno para evitar problemas de escape de comillas.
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

  # Provisioner de DESTRUCCION (se ejecuta en "terraform destroy" y tambien cuando la VM
  # se reemplaza por un cambio en triggers_replace).
  # Nota importante: si create-vm.ps1 falla a medias y el recurso queda "tainted",
  # Terraform OMITE este bloque en el siguiente apply y habra que borrar la VM huerfana a mano.
  provisioner "local-exec" {
    when        = destroy
    interpreter = ["PowerShell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File"]
    command     = "${path.module}/scripts/destroy-vm.ps1"
    environment = {
      VM_NAME = self.input.name
    }
  }
}