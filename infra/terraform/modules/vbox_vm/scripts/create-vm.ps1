$ErrorActionPreference = 'Stop'

$name       = $env:VM_NAME
$ostype     = $env:VM_OSTYPE
$cpus       = [int]$env:VM_CPUS
$memoryMb   = [int]$env:VM_MEMORY_MB
$hostOnly   = $env:HOSTONLY_ADAPTER
$baseFolder = $env:VM_BASE_FOLDER
$intnets    = @($env:INTNETS_JSON | ConvertFrom-Json)

$createArgs = @("createvm", "--name", $name, "--ostype", $ostype, "--register")
if (-not [string]::IsNullOrWhiteSpace($baseFolder)) {
  $createArgs += @("--basefolder", $baseFolder)
}
& VBoxManage @createArgs
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

& VBoxManage modifyvm $name --cpus $cpus --memory $memoryMb --nic1 hostonly --hostonlyadapter1 $hostOnly
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$nicIndex = 2
foreach ($adapter in $intnets) {
  & VBoxManage modifyvm $name "--nic$nicIndex" intnet "--intnet$nicIndex" $adapter.network
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
  $nicIndex++
}