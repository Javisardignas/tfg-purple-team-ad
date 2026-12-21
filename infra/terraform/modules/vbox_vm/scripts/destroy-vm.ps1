$ErrorActionPreference = 'Stop'

$name = $env:VM_NAME
$existingVms = & VBoxManage list vms
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$pattern = '^"' + [regex]::Escape($name) + '" '
if ($existingVms -match $pattern) {
  $info = & VBoxManage showvminfo $name --machinereadable
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

  if ($info -match 'VMState="running"') {
    & VBoxManage controlvm $name poweroff
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    Start-Sleep -Seconds 2
  }

  & VBoxManage unregistervm $name --delete
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}