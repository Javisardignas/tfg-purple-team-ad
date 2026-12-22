# Valor de retorno del modulo hijo hacia el modulo raiz
# Devuelve el nombre real registrado en VirtualBox para la VM gestionada por esta instancia.
output "vm_name" {
  value = terraform_data.vm.input.name
}