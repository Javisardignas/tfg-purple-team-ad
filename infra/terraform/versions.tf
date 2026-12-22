# Requisitos de version de Terraform
# Se exige >= 1.4 porque es la primera version que incluye de forma nativa
# el recurso "terraform_data" (evita proveedores comunitarios rotos de VirtualBox).
terraform {
  required_version = ">= 1.4"
}