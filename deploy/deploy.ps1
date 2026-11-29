# Uploads backend + admin to the Droplet and (re)starts everything.
# Usage (PowerShell, from anywhere):
#   .\deploy\deploy.ps1 -Server 203.0.113.10
#   .\deploy\deploy.ps1 -Server 203.0.113.10 -User deploy -Port 8081 -KeyFile $env:USERPROFILE\.ssh\my_key
# Needs: OpenSSH (built into Windows 10/11) and an SSH key added to the Droplet.
param(
    [Parameter(Mandatory = $true)][string]$Server,
    [string]$User = "root",
    # Same as HTTP_PORT in the server's .env (8081 when sharing the Droplet).
    [int]$Port = 80,
    # Private key file, if it isn't one SSH tries by default (id_ed25519 / id_rsa).
    [string]$KeyFile = ""
)
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$archive = Join-Path $env:TEMP "natbokh-deploy.tgz"
$sshArgs = @()
if ($KeyFile) {
    if (-not (Test-Path $KeyFile)) { throw "Key file not found: $KeyFile" }
    $sshArgs = @("-i", $KeyFile)
}

Write-Host "==> Packing backend, admin and deploy (without node_modules, target, .env)..."
tar -czf $archive -C $root `
    --exclude=node_modules --exclude=target --exclude=.angular --exclude=dist `
    --exclude=.idea --exclude=.vscode --exclude=deploy/.env `
    backend admin deploy
if ($LASTEXITCODE -ne 0) { throw "tar failed" }

Write-Host "==> Uploading to $User@$Server ..."
scp @sshArgs $archive "${User}@${Server}:/tmp/natbokh-deploy.tgz"
if ($LASTEXITCODE -ne 0) { throw "scp failed" }

Write-Host "==> Building and starting on the server (first time takes a few minutes)..."
ssh @sshArgs "${User}@${Server}" "set -e; mkdir -p /opt/natbokh && tar -xzf /tmp/natbokh-deploy.tgz -C /opt/natbokh && cd /opt/natbokh/deploy && test -f .env || { echo 'Missing /opt/natbokh/deploy/.env (copy .env.example)'; exit 1; } && docker compose up -d --build && docker compose ps"
if ($LASTEXITCODE -ne 0) { throw "remote deploy failed" }

Write-Host ""
$base = if ($Port -eq 80) { "http://$Server" } else { "http://${Server}:$Port" }
Write-Host "Done. Admin: $base/    API: $base/api/v1/dishes"
