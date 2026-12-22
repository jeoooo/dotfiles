# Windows installer. Copies configs into place; anything it replaces is moved
# to ~\.dotfiles-backup\<timestamp>\ first.
#   .\install.ps1 [-DryRun] [-Vault PATH | -AllVaults] [-Only nvim,oh-my-posh,...]
# With -Vault or -AllVaults on its own, installs only the Obsidian settings.
param(
    [ValidateSet('nvim', 'oh-my-posh', 'powershell', 'herdr', 'ccstatusline')]
    [string[]]$Only,
    [string]$Vault,
    [switch]$AllVaults,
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

if (-not $Only -and -not $Vault -and -not $AllVaults) {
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

# Enable the repo's plugins in a vault without disabling any it already has.
function Install-Plugins($source, $dest) {
    if (-not (Test-Path -LiteralPath $dest)) {
        Install-Config $source $dest
        return
    }
    $have = ConvertFrom-Json ([System.IO.File]::ReadAllText($dest))
    $want = ConvertFrom-Json ([System.IO.File]::ReadAllText($source))
    $all = @($have) + @($want) | Where-Object { $_ } | Select-Object -Unique
    $lines = $all | ForEach-Object { '  "{0}"' -f $_ }
    Install-Text ("[`n" + ($lines -join ",`n") + "`n]") $dest
}

function Install-Vault($path) {
    Write-Host "vault      $path"
    $source = (Get-Item -LiteralPath (Join-Path $repo 'obsidian')).FullName
    foreach ($file in Get-ChildItem -LiteralPath $source -Recurse -File -Filter *.json) {
        $rel = $file.FullName.Substring($source.Length + 1)
        $dest = Join-Path (Join-Path $path '.obsidian') $rel
        if ($rel -eq 'community-plugins.json') {
            Install-Plugins $file.FullName $dest
        } elseif ($rel -eq 'types.json' -and (Test-Path -LiteralPath $dest)) {
            # Property types belong to the vault's own notes, so never replace them.
            Write-Host "kept       $dest"
        } else {
            Install-Config $file.FullName $dest
        }
    }
}

if ($Vault) { Install-Vault $Vault }

if ($AllVaults) {
    $list = Join-Path $env:APPDATA 'obsidian\obsidian.json'
    if (-not (Test-Path -LiteralPath $list)) {
        throw 'No Obsidian vault list found. Open Obsidian once, or use -Vault PATH.'
    }
    $known = (ConvertFrom-Json ([System.IO.File]::ReadAllText($list))).vaults
    foreach ($entry in $known.PSObject.Properties) {
        $path = $entry.Value.path
        if (Test-Path -LiteralPath (Join-Path $path '.obsidian') -PathType Container) {
            Install-Vault $path
        } else {
            Write-Host "skipped    $path (not found)"
        }
    }
}

if ($DryRun) { Write-Host 'Dry run: nothing was changed.' }
