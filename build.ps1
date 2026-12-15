param([string]$Studio = 'D:\DevEco-Studio')
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$env:DEVECO_SDK_HOME = "$Studio\sdk"
$env:JAVA_HOME = "$Studio\jbr"
$env:Path = "$Studio\tools\node;$Studio\tools\ohpm\bin;$env:JAVA_HOME\bin;$env:Path"
& "$Studio\tools\ohpm\bin\ohpm.bat" install
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& "$Studio\tools\hvigor\bin\hvigorw.bat" --mode module -p product=default -p buildMode=release -p module=entry@default assembleHap --no-daemon
exit $LASTEXITCODE
