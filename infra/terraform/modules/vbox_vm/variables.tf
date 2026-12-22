# Interfaz de entrada del modulo hijo
# Declara los 7 parametros que infra/terraform/main.tf debe pasar por cada VM.
variable "name" { type = string }
variable "ostype" { type = string }
variable "cpus" { type = number }
variable "memory_mb" { type = number }
variable "hostonly_adapter" { type = string }
variable "vm_base_folder" { type = string }
variable "intnet_adapters" {
  type = list(object({
    network = string
    ip      = string
  }))
}