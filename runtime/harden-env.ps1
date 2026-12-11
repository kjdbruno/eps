# Makes the API's .env safe for production, without ever printing a secret.
#   powershell -File harden-env.ps1 -EnvFile C:\EPS\api\.env -Origins "http://192.168.200.87:9000,http://192.168.200.87:9001,http://192.168.200.87:9002"
#
# What it does (each only when needed, and it says what it changed):
#   NODE_ENV      set to production (the checks and the error masking only work in production)
#   JWT_SECRET    shorter than 32 characters -> replaced by 96 random hex characters. Everybody has to sign in again, once.
#   API_KEY       shorter than 16 characters -> NOT changed here (the apps carry the same value, see quasar.config.js): it is only reported
#   CORS_ORIGINS  missing or "*" -> the addresses given in -Origins
# A copy of the file is kept next to it (.env.before-harden) the first time.
param(
    [Parameter(Mandatory = $true)][string]$EnvFile,
    [string]$Origins = ''
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path $EnvFile)) { throw "Not found: $EnvFile" }
$backup = "$EnvFile.before-harden"
if (-not (Test-Path $backup)) { Copy-Item $EnvFile $backup }

$lines = [System.Collections.Generic.List[string]]::new()
Get-Content $EnvFile | ForEach-Object { $lines.Add($_) }

function Get-Setting($name) {
    foreach ($l in $lines) { if ($l -match "^\s*$name\s*=(.*)$") { return $Matches[1].Trim().Trim('"') } }
    return $null
}
function Set-Setting($name, $value) {
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match "^\s*$name\s*=") { $lines[$i] = "$name=$value"; return } }
    $lines.Add("$name=$value")
}

$changed = @()
if ((Get-Setting 'NODE_ENV') -ne 'production') { Set-Setting 'NODE_ENV' 'production'; $changed += 'NODE_ENV -> production' }

$secret = Get-Setting 'JWT_SECRET'
if (-not $secret -or $secret.Length -lt 32) {
    $bytes = New-Object byte[] 48
    [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    Set-Setting 'JWT_SECRET' (($bytes | ForEach-Object { $_.ToString('x2') }) -join '')
    $changed += 'JWT_SECRET -> new random value (everybody signs in again once)'
}

$key = Get-Setting 'API_KEY'
if (-not $key -or $key.Length -lt 16) { Write-Warning "API_KEY is only $((''+$key).Length) characters: change it here AND in the apps (VUE_APP_API_KEY), then rebuild them." }

$cors = Get-Setting 'CORS_ORIGINS'
if ((-not $cors -or $cors -eq '*' -or $cors.Contains('*')) -and $Origins) { Set-Setting 'CORS_ORIGINS' $Origins; $changed += "CORS_ORIGINS -> $Origins" }
elseif (-not $cors -or $cors.Contains('*')) { Write-Warning 'CORS_ORIGINS is still open: run again with -Origins.' }

Set-Content -Path $EnvFile -Value $lines -Encoding ascii
if ($changed.Count) { $changed | ForEach-Object { "changed: $_" } } else { 'nothing needed changing' }
