output "vm_names" {
  description = "Nombres de las VMs gestionadas por Terraform"
  value       = { for k, m in module.nodes : k => m.vm_name }
}

output "management_ips" {
  description = "IPs de gestion (Host-Only) configuradas por nodo"
  value       = { for k, v in var.vms : k => v.mgmt_ip }
}