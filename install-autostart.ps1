# Makes the PM2 apps start again by themselves after the server restarts. Run it once, ON THE SERVER, in an Administrator
# PowerShell, from the repository folder:
#     .\install-autostart.ps1
# It saves the apps PM2 has running now (`pm2 save`) and registers the scheduled task "EPS PM2 start at boot", which runs
# pm2-boot.ps1 about a minute after Windows starts - whether or not anyone signs in. Remove it with:
#     Unregister-ScheduledTask -TaskName 'EPS PM2 start at boot' -Confirm:$false
param(
    [string]$User = 'Administrator',
    [string]$TaskName = 'EPS PM2 start at boot'
)

$ErrorActionPreference = 'Stop'
$script = Join-Path $PSScriptRoot 'pm2-boot.ps1'
if (-not (Test-Path $script)) { throw "pm2-boot.ps1 was not found next to this script ($script)" }

Write-Host '1. saving the apps PM2 has running now'
pm2 save
if ($LASTEXITCODE -ne 0) { throw 'pm2 save failed' }

Write-Host "2. registering the task '$TaskName' (runs as $User, at start-up, whether or not anyone is signed in)"
$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$script`""
$trigger = New-ScheduledTaskTrigger -AtStartup
$trigger.Delay = 'PT45S'
# S4U: runs as that account without a stored password
$principal = New-ScheduledTaskPrincipal -UserId "$env:COMPUTERNAME\$User" -LogonType S4U -RunLevel Highest
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit ([TimeSpan]::Zero) -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)
Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Description 'Starts the saved PM2 apps (EPS and the others) after the server restarts' -Force | Out-Null
$t = Get-ScheduledTask -TaskName $TaskName
Write-Host ("   registered: state={0}, trigger=at start-up (+45 s), runs as {1}" -f $t.State, $t.Principal.UserId)
Write-Host 'Done. The apps come back by themselves after a restart; the log is C:\Dev\logs\pm2-boot.log'
