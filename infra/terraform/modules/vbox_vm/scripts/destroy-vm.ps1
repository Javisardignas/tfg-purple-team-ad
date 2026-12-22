# Script de apagado y eliminacion segura de 1 VM en VirtualBox
# Invocado por modules/vbox_vm/main.tf en "terraform destroy" (when = destroy).

# Detener ejecución si hay algún error y evitar falsos positivos
$ErrorActionPreference = 'Stop'

# Leemos nombre de VM
$name = $env:VM_NAME

# Obtenemos lista de VMs registradas en VirtualBox
$existingVms = & VBoxManage list vms
# Si comando de VirtualBox falla, aborta y avisa a Terraform
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# Contruimos patrón regex exacto oara evitar borrar otra VM con comienzo de nombre igual 
$pattern = '^"' + [regex]::Escape($name) + '" '

# Apagamos y borramos VM si existe en VirtualBox
if ($existingVms -match $pattern) {
  # Consultamos estado actual de VM en formato máquina
  $info = & VBoxManage showvminfo $name --machinereadable
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

  # Si máquina encendida, forzamos apagado antes de borrar
  if ($info -match 'VMState="running"') {
    & VBoxManage controlvm $name poweroff
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    # Tiempo de espera para liberación de bloqueos sobre archivos de la VM
    Start-Sleep -Seconds 2
  }

  # Desregistro de Vm en VirtualBox y borrado completo de carpeta y discos del PC
  & VBoxManage unregistervm $name --delete
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}