# Updates an EPS server (Windows + PM2) to the latest code on GitHub. Same method as the RevApp server (192.168.200.84).
#
# First time on a server (installs the project in C:\Dev\eps):
#     git clone https://github.com/kjdbruno/eps.git C:\Dev\eps
#     cd C:\Dev\eps
#     .\deploy.ps1 -Seed -DbPass '<the MySQL password of eps_app>'
#   (needs git, node 20+, npm, pm2 and MySQL's mysqldump on the server. The database and its user must exist first:
#      CREATE DATABASE db_eps_ai CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
#      CREATE USER 'eps_app'@'localhost' IDENTIFIED BY '<password>';
#      GRANT ALL PRIVILEGES ON db_eps_ai.* TO 'eps_app'@'localhost'; FLUSH PRIVILEGES;)
#
# Later updates - run it ON THE SERVER, from the repository folder:
#     git pull origin main
#     .\deploy.ps1                      # asks nothing; stops at the first problem
#     .\deploy.ps1 -SkipMigrate         # code only, leave the database alone
#     .\deploy.ps1 -ServerHost 192.168.200.13
#
# What it does, in order:
#   1. creates eps-api-express-js\.env on the first run (new JWT secret and API key, this server's addresses) and keeps it out of git's way
#   2. npm install in every app
#   3. backs up the database (mysqldump) into .\backups, runs the pending migrations (and the first-run seeders with -Seed)
#   4. restarts everything under PM2 (node pm2-start.js); the web apps are told this server's API address and key through the
#      environment (EPS_BACKEND_URL / EPS_API_KEY), so no source file is edited
#   5. opens the firewall ports (when run as Administrator) and checks the ports
param(
    [string]$ServerHost = '192.168.200.13',
    [string]$DbUser = 'eps_app',
    [string]$DbPass = '',
    [string]$DbName = 'db_eps_ai',
    [switch]$Seed,
    [switch]$SkipMigrate
)

$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

function Step($text) { Write-Host "`n==> $text" -ForegroundColor Cyan }
function Need($cmd) { if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) { throw "'$cmd' was not found on this server. Install it first." } }
Need git; Need node; Need npm; Need pm2

$api  = Join-Path $PSScriptRoot 'eps-api-express-js'
$apps = @('eps-api-express-js', 'eps-www-quasar-external', 'eps-www-quasar-internal', 'eps-www-quasar-kiosk')
$ports = @{ api = 1000; portal = 9000; staff = 9001; kiosk = 9002 }
$envFile = Join-Path $api '.env'

function Get-EnvValue($text, $key) { $m = [regex]::Match($text, "(?m)^$key=(.*)$"); if ($m.Success) { $m.Groups[1].Value.Trim() } else { '' } }
function New-Secret($bytes) { $b = New-Object byte[] $bytes; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b); -join ($b | ForEach-Object { $_.ToString('x2') }) }

# ---------------------------------------------------------------- 1. this server's own settings
Step "The API settings (.env)"
if (-not (Test-Path $envFile)) {
    $origins = "http://${ServerHost}:$($ports.portal),http://${ServerHost}:$($ports.staff),http://${ServerHost}:$($ports.kiosk)"
    $lines = @(
        'NODE_ENV=production',
        "PORT=$($ports.api)",
        'DB_HOST=localhost', 'DB_PORT=3306', "DB_USER=$DbUser", "DB_PASS=$DbPass", "DB_NAME=$DbName", 'DB_DIALECT=mysql',
        "JWT_SECRET=$(New-Secret 48)",
        "API_KEY=$(New-Secret 32)",
        "CORS_ORIGINS=$origins",
        "PORTAL_URL=http://${ServerHost}:$($ports.portal)",
        '# fill these in when you have them: email (Gmail app password) and at least one AI key',
        'MAIL_USER=', 'MAIL_PASS=', 'OPENAI_API_KEY=', 'ANTHROPIC_API_KEY=', 'GEMINI_API_KEY=', 'GROQ_API_KEY=', 'OPENROUTER_API_KEY=', 'CEREBRAS_API_KEY='
    )
    Set-Content -Path $envFile -Value $lines -Encoding ASCII
    Write-Host "  created $envFile (new secrets; keep this file private)"
} else {
    Write-Host '  already there (left as it is)'
}

# ---------------------------------------------------------------- 2. packages
Step 'Installing packages (this can take a few minutes)'
foreach ($a in $apps) {
    if (-not (Test-Path (Join-Path $a 'package.json'))) { Write-Host "  skip $a (no package.json)"; continue }
    Write-Host "  $a"
    Push-Location $a
    try { npm install --no-audit --no-fund --loglevel=error; if ($LASTEXITCODE -ne 0) { throw "npm install failed in $a" } }
    finally { Pop-Location }
}

# ---------------------------------------------------------------- 3. database
if ($SkipMigrate) {
    Step 'Skipping the database (-SkipMigrate)'
} else {
    $envText = Get-Content $envFile -Raw
    $dbHost = Get-EnvValue $envText 'DB_HOST'; $dbPort = Get-EnvValue $envText 'DB_PORT'; $u = Get-EnvValue $envText 'DB_USER'; $p = Get-EnvValue $envText 'DB_PASS'; $n = Get-EnvValue $envText 'DB_NAME'
    if (-not $dbHost) { $dbHost = 'localhost' }; if (-not $dbPort) { $dbPort = '3306' }

    $file = $null
    Step 'Backing up the database'
    Need mysqldump
    New-Item -ItemType Directory -Force -Path (Join-Path $PSScriptRoot 'backups') | Out-Null
    $file = Join-Path $PSScriptRoot ("backups/{0}_{1}.sql" -f $n, (Get-Date -Format 'yyyyMMdd_HHmm'))
    # the password goes in a temporary options file, not on the command line
    $cnf = New-TemporaryFile
    try {
        Set-Content -Path $cnf -Value "[client]`nuser=$u`npassword=$p`nhost=$dbHost`nport=$dbPort"
        mysqldump "--defaults-extra-file=$cnf" --single-transaction --routines --result-file="$file" $n
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path $file)) { throw 'The database backup failed (is the database created and DB_PASS right?). Nothing was migrated.' }
    } finally { Remove-Item $cnf -Force -ErrorAction SilentlyContinue }
    Write-Host ("  saved {0} ({1:N1} MB)" -f $file, ((Get-Item $file).Length / 1MB))

    Step 'Running the migrations'
    Push-Location $api
    try {
        # (a native command's stderr must not stop the script in Windows PowerShell 5.1, so this one lists with 'Continue')
        $ErrorActionPreference = 'Continue'
        npx sequelize-cli db:migrate:status 2>&1 | Select-String -Pattern '^down' | ForEach-Object { Write-Host "  pending: $($_.Line)" }
        $ErrorActionPreference = 'Stop'
        npx sequelize-cli db:migrate
        if ($LASTEXITCODE -ne 0) { throw "A migration failed. The backup is at $file" }
        if ($Seed) {
            Step 'Seeding the first-run data (offices, Super Administrator, mandates, holidays, canned messages)'
            foreach ($s in '20250313033155-OfficeSeeder.js', '20250526040047-UserSeeder.js', '20260901030000-OfficeMandateSeeder.js', '20260901070000-HolidaySeeder.js', '20261028030000-CannedMessageSeeder.js') {
                Write-Host "  $s"
                npx sequelize-cli db:seed --seed $s
                if ($LASTEXITCODE -ne 0) { throw "Seeder $s failed. It may already have been run (then drop -Seed)." }
            }
        }
    } finally { Pop-Location }
}

# ---------------------------------------------------------------- 4. restart
# The web apps read their API address and key from the environment of the process that starts them (see ecosystem.config.js).
Step 'Restarting the apps under PM2'
$envText = Get-Content $envFile -Raw
$env:EPS_BACKEND_URL = "http://${ServerHost}:$($ports.api)"
$env:EPS_API_KEY = Get-EnvValue $envText 'API_KEY'
if (-not $env:EPS_API_KEY) { throw 'API_KEY is empty in eps-api-express-js\.env' }
node pm2-start.js
pm2 status

# ---------------------------------------------------------------- 5. firewall and ports
Step 'Opening the firewall ports'
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($isAdmin) {
    foreach ($kv in $ports.GetEnumerator()) {
        $name = "EPS $($kv.Key) $($kv.Value)"
        if (-not (Get-NetFirewallRule -DisplayName $name -ErrorAction SilentlyContinue)) {
            New-NetFirewallRule -DisplayName $name -Direction Inbound -Protocol TCP -LocalPort $kv.Value -Action Allow | Out-Null
            Write-Host "  opened $($kv.Value)"
        }
    }
} else { Write-Host '  not an Administrator PowerShell: open ports 1000, 9000, 9001, 9002 yourself' }

Step 'Checking the ports'
Start-Sleep -Seconds 25
foreach ($p in $ports.api, $ports.portal, $ports.staff, $ports.kiosk) {
    $up = (Test-NetConnection -ComputerName localhost -Port $p -WarningAction SilentlyContinue -InformationLevel Quiet)
    Write-Host ("  {0,5}  {1}" -f $p, $(if ($up) { 'listening' } else { 'not yet (dev servers can take a minute)' }))
}
Write-Host "`nDone." -ForegroundColor Green
Write-Host "  Staff app      http://${ServerHost}:$($ports.staff)   (sign in as SuperAdministrator; it asks for a new password at once)"
Write-Host "  Citizen portal http://${ServerHost}:$($ports.portal)"
Write-Host "  Kiosk          http://${ServerHost}:$($ports.kiosk)"
Write-Host "  API            http://${ServerHost}:$($ports.api)"
Write-Host 'Run .\install-autostart.ps1 once (Administrator) so the apps come back after a restart.'
