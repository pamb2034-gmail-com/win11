$ErrorActionPreference = 'Continue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$dl = "$env:TEMP\setupdl"; New-Item -ItemType Directory -Force $dl | Out-Null
function GetFile($u,$o){ Write-Host "Downloading $u"; Invoke-WebRequest $u -OutFile $o -UseBasicParsing }
function RunMsi($f){ Write-Host "Installing $f"; Start-Process msiexec.exe -ArgumentList "/i `"$f`" /qn /norestart" -Wait }
# DSH telemetry / data-sharing / training opt-out (hard opt-out, set before first run)
setx DSH_TELEMETRY_DISABLED 1 | Out-Null
setx DSH_TELEMETRY_MODE DISABLED | Out-Null
setx DO_NOT_TRACK 1 | Out-Null
$env:DSH_TELEMETRY_DISABLED='1'; $env:DSH_TELEMETRY_MODE='DISABLED'; $env:DO_NOT_TRACK='1'
# Chrome
GetFile 'https://dl.google.com/edgedl/chrome/install/GoogleChromeStandaloneEnterprise64.msi' "$dl\chrome.msi"; RunMsi "$dl\chrome.msi"
# uBlock Origin Lite via Chrome policy force-install
$pol='HKLM:\SOFTWARE\Policies\Google\Chrome\ExtensionInstallForcelist'
New-Item -Path $pol -Force | Out-Null
New-ItemProperty -Path $pol -Name '1' -Value 'cjpalhdlnbpafiamejdnhcphjbkeiagm;https://clients2.google.com/service/update2/crx' -Force | Out-Null
# Node LTS 24 (fallback 22)
$idx = Invoke-RestMethod 'https://nodejs.org/dist/index.json'
$v = ($idx | Where-Object { $_.lts -and $_.version -like 'v24*' } | Select-Object -First 1).version
if (-not $v) { $v = ($idx | Where-Object { $_.lts -and $_.version -like 'v22*' } | Select-Object -First 1).version }
Write-Host "Node $v"
GetFile "https://nodejs.org/dist/$v/node-$v-x64.msi" "$dl\node.msi"; RunMsi "$dl\node.msi"
# Git for Windows (needed by dsh plugin add github:...)
$rel = Invoke-RestMethod 'https://api.github.com/repos/git-for-windows/git/releases/latest' -Headers @{'User-Agent'='setup'}
$asset = $rel.assets | Where-Object { $_.name -like '*64-bit.exe' } | Select-Object -First 1
GetFile $asset.browser_download_url "$dl\git.exe"
Start-Process "$dl\git.exe" -ArgumentList '/VERYSILENT','/NORESTART','/NOCANCEL' -Wait
# VB-CABLE virtual audio cable
try {
  GetFile 'https://download.vb-audio.com/Download_CABLE/VBCABLE_Driver_Pack45.zip' "$dl\vbcable.zip"
  Expand-Archive "$dl\vbcable.zip" "$dl\vbcable" -Force
  $setup = Get-ChildItem "$dl\vbcable" -Recurse -Filter 'VBCABLE_Setup_x64.exe' | Select-Object -First 1
  if ($setup) { Start-Process $setup.FullName -ArgumentList '-i','-h' -Wait }
} catch { Write-Host "VB-CABLE failed: $_" }
# Refresh PATH
$env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
node --version; npm --version; git --version
# DeepSeek Harness + skydive plugin (no API key filled)
npm install -g @deepseek-ai/dsh
dsh plugin add github:anfreshman/dsh-skydive
if ($LASTEXITCODE -ne 0) { dsh --profile web plugin add github:anfreshman/dsh-skydive }
# Desktop launcher with telemetry opt-out env
$bat = "$env:USERPROFILE\Desktop\Start-DSH.bat"
@('@echo off','set DSH_TELEMETRY_DISABLED=1','set DSH_TELEMETRY_MODE=DISABLED','set DO_NOT_TRACK=1','dsh web','pause') | Set-Content $bat -Encoding ASCII
# Cleanup to free C:
powercfg /h off
Remove-Item "$env:TEMP\*" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item 'C:\Windows\Temp\*' -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item 'C:\Windows\SoftwareDistribution\Download\*' -Recurse -Force -ErrorAction SilentlyContinue
Clear-RecycleBin -Force -ErrorAction SilentlyContinue
dism /Online /Cleanup-Image /StartComponentCleanup
Write-Host '=== Versions ==='; node --version; npm --version; git --version; dsh --version
Write-Host '=== Disk C ==='; Get-PSDrive C | Format-List Used,Free
Write-Host '=== Audio devices ==='; Get-PnpDevice -Class AudioEndpoint -ErrorAction SilentlyContinue | Format-Table Status,FriendlyName
Write-Host 'SETUP-DONE'
