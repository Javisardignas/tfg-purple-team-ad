# Salida final mostrada en terminal tras "terraform apply" (y "terraform output")
# Recorre el mapa module.nodes (k = clave como "DC01", m = instancia del modulo hijo).
output "vm_names" {
  description = "Nombres de las VMs gestionadas por Terraform"
  value       = { for k, m in module.nodes : k => m.vm_name }
}

# Resume las IPs de gestion (Host-Only) configuradas para tenerlas a mano al crear el inventario.
output "management_ips" {
  description = "IPs de gestion (Host-Only) configuradas por nodo"
  value       = { for k, v in var.vms : k => v.mgmt_ip }
}