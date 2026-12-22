# Declaracion de variables globales del laboratorio
# Solo define nombres, tipos y valores por defecto (los valores reales van en terraform.tfvars).
variable "project_prefix" {
  description = "Prefijo comun para nombrar las VMs en VirtualBox"
  type        = string
  default     = "tfg-ad"
}

variable "domain_name" {
  description = "Nombre del dominio Active Directory"
  type        = string
  default     = "corp.local"
}

variable "hostonly_adapter" {
  description = "Nombre exacto del adaptador Host-Only en VirtualBox (ver VBoxManage list hostonlyifs)"
  type        = string
}

variable "hostonly_cidr" {
  description = "Subred aislada de gestion y telemetria"
  type        = string
  default     = "192.168.195.0/24"
}

variable "host_ip" {
  description = "IP del equipo anfitrion en la red Host-Only"
  type        = string
  default     = "192.168.195.1"
}

variable "vm_base_folder" {
  description = "Carpeta local para almacenar discos/VMs (vacio = carpeta por defecto de VirtualBox)"
  type        = string
  default     = ""
}

# Mapa de las 3 subredes internas aisladas (intnet_dmz, intnet_corp, intnet_core).
variable "subnets" {
  description = "Subredes internas aisladas (intnet)"
  type = map(object({
    name    = string
    cidr    = string
    gateway = string
  }))
}

# Mapa de las 5 VMs del laboratorio; la clave (DC01, SRV01, etc.) se usa como nombre de instancia.
variable "vms" {
  description = "Definicion parametrizada de las maquinas virtuales del laboratorio"
  type = map(object({
    role      = string
    ostype    = string
    cpus      = number
    memory_mb = number
    disk_gb   = number
    mgmt_ip   = string
    intnet_adapters = list(object({
      network = string
      ip      = string
    }))
  }))
}