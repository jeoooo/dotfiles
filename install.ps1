# Windows installer. Copies configs into place; anything it replaces is moved
# to ~\.dotfiles-backup\<timestamp>\ first.
#   .\install.ps1 [-DryRun] [-Vault PATH] [-Only nvim,oh-my-posh,...]
# With -Vault on its own, installs only the Obsidian settings.
param(
    [ValidateSet('nvim', 'oh-my-posh', 'powershell', 'herdr', 'ccstatusline')]
    [string[]]$Only,
    [string]$Vault,
    [switch]$DryRun
)
$ErrorActionPreference = 'Stop'

$repo = $PSScriptRoot
$backup = Join-Path $HOME ('.dotfiles-backup\{0}-{1}' -f (Get-Date -Format 'yyyyMMdd-HHmmss'), $PID)
$poshConfig = Join-Path $HOME '.config\oh-my-posh\config.json'

if ($Vault) {
    if (-not (Test-Path -LiteralPath (Join-Path $Vault '.obsidian') -PathType Container)) {
        throw "Not an Obsidian vault (no .obsidian folder): $Vault"
    }
    $Vault = (Resolve-Path -LiteralPath $Vault).ProviderPath
}

# Relative path and hash of every file, ignoring .git, to compare files or folders.
function Get-Snapshot($path) {
    if (Test-Path -LiteralPath $path -PathType Leaf) {
        return (Get-FileHash -LiteralPath $path).Hash
    }
    $root = (Get-Item -LiteralPath $path -Force).FullName
    $lines = Get-ChildItem -LiteralPath $root -Recurse -File -Force | ForEach-Object {
        $rel = $_.FullName.Substring($root.Length + 1)
        if ($rel -notlike '.git\*') { "$rel $((Get-FileHash -LiteralPath $_.FullName).Hash)" }
    }
    return (($lines | Sort-Object) -join "`n")
}

# Copy a file or folder, backing up whatever is at the destination.
function Install-Config($source, $dest) {
    $exists = Test-Path -LiteralPath $dest
    if ($exists -and (Get-Snapshot $source) -eq (Get-Snapshot $dest)) {
        Write-Host "unchanged  $dest"
        return
    }
    if ($DryRun) {
        if ($exists) { Write-Host "would replace  $dest" } else { Write-Host "would create   $dest" }
        return
    }
    if ($exists) {
        $saved = Join-Path $backup ($dest -replace ':', '')
        New-Item -ItemType Directory -Force -Path (Split-Path $saved) | Out-Null
        Move-Item -LiteralPath $dest -Destination $saved
        Write-Host "backed up  $dest -> $saved"
    }
    New-Item -ItemType Directory -Force -Path (Split-Path $dest) | Out-Null
    Copy-Item -LiteralPath $source -Destination $dest -Recurse
    Write-Host "installed  $dest"
}

# Install generated text by way of a temporary file.
function Install-Text($text, $dest) {
    $tmp = [System.IO.Path]::GetTempFileName()
    try {
        [System.IO.File]::WriteAllText($tmp, $text)
        Install-Config $tmp $dest
    } finally {
        Remove-Item -LiteralPath $tmp
    }
}

if (-not $Only -and -not $Vault) {
    $Only = 'nvim', 'oh-my-posh', 'powershell', 'herdr', 'ccstatusline'
}

foreach ($name in $Only) {
    switch ($name) {
        'nvim' {
            Install-Config (Join-Path $repo 'nvim') (Join-Path $env:LOCALAPPDATA 'nvim')
        }
        'oh-my-posh' {
            Install-Config (Join-Path $repo 'oh-my-posh\config.json') $poshConfig
        }
        'powershell' {
            # Point the profile at the oh-my-posh config installed above.
            $text = [System.IO.File]::ReadAllText((Join-Path $repo 'powershell\config.ps1'))
            $text = $text.Replace('C:\Users\<USERNAME>\Documents\Powershell\config.json', $poshConfig)
            Install-Text $text $PROFILE
        }
        'herdr' {
            $shell = 'powershell.exe'
            if (Get-Command pwsh -ErrorAction SilentlyContinue) { $shell = 'pwsh' }
            $text = [System.IO.File]::ReadAllText((Join-Path $repo 'herdr\config.toml')).TrimEnd()
            $text += "`n`n[terminal]`ndefault_shell = `"$shell`"`n"
            Install-Text $text (Join-Path $env:APPDATA 'herdr\config.toml')
        }
        'ccstatusline' {
            Install-Config (Join-Path $repo 'ccstatusline\settings.json') (Join-Path $HOME '.config\ccstatusline\settings.json')
        }
    }
}

if ($Vault) {
    $source = (Get-Item -LiteralPath (Join-Path $repo 'obsidian')).FullName
    Get-ChildItem -LiteralPath $source -Recurse -File -Filter *.json | ForEach-Object {
        $rel = $_.FullName.Substring($source.Length + 1)
        Install-Config $_.FullName (Join-Path (Join-Path $Vault '.obsidian') $rel)
    }
}

if ($DryRun) { Write-Host 'Dry run: nothing was changed.' }
