# Starts the PM2 apps again after the server has been restarted. It is run by the scheduled task "EPS PM2 start at boot"
# (made by install-autostart.ps1), not by hand.
#
# - waits for MySQL, so the API does not start before its database
# - runs `pm2 resurrect` (the apps saved by `pm2 save`) only when PM2 has nothing running, so it can never start copies
# - then stays running: Windows ends everything a task started when the task ends, so this script is what keeps the apps alive.
#   Stopping the task ("Stop-ScheduledTask -TaskName 'EPS PM2 start at boot'") therefore stops the PM2 apps it started.
# Everything it does is written to C:\Dev\logs\pm2-boot.log.
param(
    [string]$Pm2Home = 'C:\Users\Administrator\.pm2',
    [string]$PuppeteerCache = 'C:\Users\Administrator\.cache\puppeteer',
    [string]$Pm2Cmd = ''
)

$ErrorActionPreference = 'Continue'
New-Item -ItemType Directory -Force 'C:\Dev\logs' | Out-Null
$log = 'C:\Dev\logs\pm2-boot.log'
function Log($text) { Add-Content -Path $log -Value ("{0:yyyy-MM-dd HH:mm:ss}  {1}" -f (Get-Date), $text) }

# the environment the apps need, which a task running without a sign-in does not have
$env:PM2_HOME = $Pm2Home
if (Test-Path $PuppeteerCache) { $env:PUPPETEER_CACHE_DIR = $PuppeteerCache }
$env:Path = "C:\Program Files\nodejs;C:\Program Files\Git\cmd;" + $env:Path
# where PM2 is: next to node (older servers) or in the npm folder of the account that installed it (npm install -g pm2)
if (-not $Pm2Cmd) {
    $Pm2Cmd = @('C:\Program Files\nodejs\pm2.cmd', 'C:\Users\Administrator\AppData\Roaming\npm\pm2.cmd') | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $Pm2Cmd) { $c = Get-Command pm2.cmd -ErrorAction SilentlyContinue; if ($c) { $Pm2Cmd = $c.Source } }
}

Log "started (PM2_HOME=$Pm2Home, pm2=$Pm2Cmd)"
if (-not $Pm2Cmd) { Log 'pm2.cmd was not found: nothing started'; exit 1 }

# MySQL first (up to 3 minutes)
for ($i = 0; $i -lt 36; $i++) {
    $svc = Get-Service -Name 'MySQL80' -ErrorAction SilentlyContinue
    if (-not $svc -or $svc.Status -eq 'Running') { break }
    Start-Sleep -Seconds 5
}
Log ("MySQL service: " + $(if ($svc) { $svc.Status } else { 'not found (not waited for)' }))

# the apps that are running already, if any
$jlist = (& $Pm2Cmd jlist 2>$null | Out-String)
$online = ([regex]::Matches($jlist, '"status":"online"')).Count
if ($online -gt 0) {
    Log "PM2 already has $online app(s) online: nothing to start"
} else {
    Log 'PM2 has nothing running: resurrecting the saved apps'
    (& $Pm2Cmd resurrect 2>&1 | Out-String) -split "`r?`n" | Where-Object { $_.Trim() } | ForEach-Object { Log "  pm2: $_" }
    Start-Sleep -Seconds 20
    $after = (& $Pm2Cmd jlist 2>$null | Out-String)
    Log ("after resurrect: {0} app(s) online" -f ([regex]::Matches($after, '"status":"online"')).Count)
}

# stay alive (see the top of this file)
while ($true) { Start-Sleep -Seconds 3600 }
