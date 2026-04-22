#!/usr/bin/env pwsh
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$RepoDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$UserDir = Join-Path $env:APPDATA 'VSCodium\User'
$Cli     = 'codium'

function Test-SymlinkCapability {
    $probeTarget = Join-Path $env:TEMP ("symlink-target-" + [guid]::NewGuid())
    $probeLink   = Join-Path $env:TEMP ("symlink-probe-"  + [guid]::NewGuid())
    Set-Content -LiteralPath $probeTarget -Value 'x'
    try {
        New-Item -ItemType SymbolicLink -Path $probeLink -Target $probeTarget -ErrorAction Stop | Out-Null
        Remove-Item -LiteralPath $probeLink -Force
        Remove-Item -LiteralPath $probeTarget -Force
        return $true
    } catch {
        if (Test-Path -LiteralPath $probeTarget) { Remove-Item -LiteralPath $probeTarget -Force }
        return $false
    }
}

function Link-File {
    param([string]$Name)

    $src  = Join-Path $RepoDir $Name
    $dest = Join-Path $UserDir $Name

    if (-not (Test-Path -LiteralPath $src)) {
        Write-Host "skip $Name (not in repo)"
        return
    }

    $existing = Get-Item -LiteralPath $dest -Force -ErrorAction SilentlyContinue
    if ($existing -and $existing.LinkType -eq 'SymbolicLink') {
        $currentTarget = @($existing.Target) | Select-Object -First 1
        if ($currentTarget -eq $src) {
            Write-Host "ok   $Name (already linked)"
            return
        }
    }

    if ($existing) {
        $stamp  = Get-Date -Format 'yyyyMMdd-HHmmss'
        $backup = "$dest.bak.$stamp"
        Move-Item -LiteralPath $dest -Destination $backup
        Write-Host "back $Name -> $(Split-Path $backup -Leaf)"
    }

    New-Item -ItemType SymbolicLink -Path $dest -Target $src | Out-Null
    Write-Host "link $Name"
}

function Install-Extensions {
    $list = Join-Path $RepoDir 'extensions.txt'
    if (-not (Test-Path -LiteralPath $list)) {
        Write-Host "skip extensions (no extensions.txt)"
        return
    }
    if (-not (Get-Command $Cli -ErrorAction SilentlyContinue)) {
        Write-Host "skip extensions ($Cli not on PATH)"
        return
    }

    $installed = & $Cli --list-extensions | ForEach-Object { $_.ToLower() }

    Get-Content -LiteralPath $list | ForEach-Object {
        $ext = ($_ -replace '#.*$', '').Trim()
        if (-not $ext) { return }

        if ($installed -contains $ext.ToLower()) {
            Write-Host "ok   $ext (already installed)"
        } else {
            Write-Host "inst $ext"
            try {
                & $Cli --install-extension $ext --force | Out-Null
                if ($LASTEXITCODE -ne 0) { throw }
            } catch {
                Write-Host "fail $ext (not available on this marketplace?)"
            }
        }
    }
}

if (-not (Test-SymlinkCapability)) {
    Write-Host "error: cannot create symlinks on this system." -ForegroundColor Red
    Write-Host "Fix with one of:"
    Write-Host "  - Enable Developer Mode: Settings > Privacy and security > For developers > Developer Mode = On"
    Write-Host "  - Or re-run this script in an Administrator PowerShell"
    exit 1
}

New-Item -ItemType Directory -Path $UserDir -Force | Out-Null
Link-File 'settings.json'
Link-File 'keybindings.json'
Install-Extensions
Write-Host "done."
