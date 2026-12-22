# Script de creacion del "chasis" de la VM en VirtualBox
# Invocado por modules/vbox_vm/main.tf en "terraform apply".

# Detener ejecución si hay algún error y evitar falsos positivos  
$ErrorActionPreference = 'Stop'

# Lee parámetros que Terraform pasa como variables de entorno 
$name       = $env:VM_NAME
$ostype     = $env:VM_OSTYPE
$cpus       = [int]$env:VM_CPUS
$memoryMb   = [int]$env:VM_MEMORY_MB
$hostOnly   = $env:HOSTONLY_ADAPTER
$baseFolder = $env:VM_BASE_FOLDER

# Convierte lista de redes internas (JSON) en objetos de PowerShell
$parsed  = ConvertFrom-Json -InputObject $env:INTNETS_JSON
$intnets = @()
if ($null -ne $parsed) {
  if ($parsed -is [System.Array]) {
    $intnets = $parsed
  } else {
    $intnets = @($parsed)
  }
}

# Prepara los argumentos para crear y registrar la VM en VirtualBox
$createArgs = @("createvm", "--name", $name, "--ostype", $ostype, "--register")
# Por si indicamos carpeta base personalizada, añadimos parámetro --basefolder
if (-not [string]::IsNullOrWhiteSpace($baseFolder)) {
  $createArgs += @("--basefolder", $baseFolder)
}
# Ejecutamos con esos argumentos y aborta si devuleve error
& VBoxManage @createArgs
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# Asigna CPU, RAM y configura Adaptador 1 en modo Host-Only (red de gestión y telemetría)
& VBoxManage modifyvm $name --cpus $cpus --memory $memoryMb --nic1 hostonly --hostonlyadapter1 $hostOnly
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# Configura redes internas aisladas (intnet_dmz, intnet_corp, intenet_core)
# Comenzamos con Adaptador 2 porque el 1 es de Host-Only 
$nicIndex = 2
foreach ($adapter in $intnets) {
  $netName = [string]$adapter.network
  & VBoxManage modifyvm $name "--nic$nicIndex" intnet "--intnet$nicIndex" $netName
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
  $nicIndex++
}