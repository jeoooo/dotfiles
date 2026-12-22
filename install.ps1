# Windows installer. Copies configs into place; anything it replaces is moved
# to ~\.dotfiles-backup\<timestamp>\ first.
#   .\install.ps1 [-DryRun] [-Wire] [-ShowUnchanged] [-Vault PATH | -AllVaults] [-NoPlugins] [-Only nvim,oh-my-posh,...]
#   .\install.ps1 -Check
# Names for -Only: nvim, oh-my-posh, powershell, herdr, ccstatusline, android-studio.
# With no -Only, installs all of them except android-studio, which you must name.
#   -Check           list missing apps and fonts, and whether Claude Code uses
#                    ccstatusline. Installs nothing.
#   -Wire            also add the ccstatusline statusLine to ~\.claude\settings.json
#                    (backed up first). Without it, you only get a note.
#   -ShowUnchanged   also list the files that are already up to date.
# With -Vault or -AllVaults on its own, installs only the Obsidian settings.
# Missing Obsidian plugins and themes are downloaded unless -NoPlugins is given.
# A real run ends with a summary and saves install.log, a record of what it did and
# where each replaced file went, in its backup folder.
param(
    [ValidateSet('nvim', 'oh-my-posh', 'powershell', 'herdr', 'ccstatusline', 'android-studio')]
    [string[]]$Only,
    [string]$Vault,
    [switch]$AllVaults,
    [switch]$NoPlugins,
    [switch]$DryRun,
    [switch]$Check,
    [switch]$Wire,
    [switch]$ShowUnchanged
)
$ErrorActionPreference = 'Stop'

$repo = $PSScriptRoot
$backup = Join-Path $HOME ('.dotfiles-backup\{0}-{1}' -f (Get-Date -Format 'yyyyMMdd-HHmmss'), $PID)
$poshConfig = Join-Path $HOME '.config\oh-my-posh\config.json'
$cmdline = $PSBoundParameters.GetEnumerator() | ForEach-Object {
    if ($_.Value -is [switch]) { "-$($_.Key)" } else { "-$($_.Key) $($_.Value -join ',')" }
}
# Every action is recorded here, so the summary and log can count them.
$events = [System.Collections.Generic.List[string]]::new()

if ($Vault) {
    if (-not (Test-Path -LiteralPath (Join-Path $Vault '.obsidian') -PathType Container)) {
        throw "Not an Obsidian vault (no .obsidian folder): $Vault"
    }
    $Vault = (Resolve-Path -LiteralPath $Vault).ProviderPath
}

# Print PATH with the home folder shortened to ~.
function Get-Short([string]$path) {
    if ($path.StartsWith($HOME, [System.StringComparison]::OrdinalIgnoreCase)) {
        return '~' + $path.Substring($HOME.Length)
    }
    return $path
}

# Print one line and record it. $kind picks the prefix.
# 'backup' and (unless -ShowUnchanged) 'unchanged' are recorded but not printed.
function Write-Event([string]$kind, [string]$text, [string]$log) {
    if (-not $log) { $log = $text }
    $events.Add("$kind`t$log")
    $label = $kind -replace '_', ' '
    switch ($kind) {
        'backup' { }
        'unchanged' { if ($ShowUnchanged) { Write-Host ('{0,-14} {1}' -f $label, $text) } }
        'note' { Write-Host "note: $text" }
        'hint' { Write-Host "  $text" }
        'warn' { Write-Warning $text }
        'failed' { Write-Warning "FAILED: $text" }
        default { Write-Host ('{0,-14} {1}' -f $label, $text) }
    }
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
    $short = Get-Short $dest
    $exists = Test-Path -LiteralPath $dest
    if ($exists -and (Get-Snapshot $source) -eq (Get-Snapshot $dest)) {
        Write-Event 'unchanged' $short
        return
    }
    if ($DryRun) {
        if ($exists) { Write-Event 'would_replace' $short } else { Write-Event 'would_create' $short }
        return
    }
    if ($exists) {
        $saved = Join-Path $backup ($dest -replace ':', '')
        New-Item -ItemType Directory -Force -Path (Split-Path $saved) | Out-Null
        Move-Item -LiteralPath $dest -Destination $saved
        Write-Event 'backup' '' "$short -> $(Get-Short $saved)"
    }
    New-Item -ItemType Directory -Force -Path (Split-Path $dest) | Out-Null
    Copy-Item -LiteralPath $source -Destination $dest -Recurse
    if ($exists) { Write-Event 'replaced' $short } else { Write-Event 'installed' $short }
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

# Copy a file into the backup folder (it stays in place), once per run.
function Backup-File($path) {
    if (-not (Test-Path -LiteralPath $path)) { return }
    $saved = Join-Path $backup ($path -replace ':', '')
    # Keep the first copy: it's the original.
    if (Test-Path -LiteralPath $saved) { return }
    New-Item -ItemType Directory -Force -Path (Split-Path $saved) | Out-Null
    Copy-Item -LiteralPath $path -Destination $saved
    Write-Event 'backup' '' "$(Get-Short $path) -> $(Get-Short $saved)"
}

# Point Claude Code at ccstatusline, keeping its other settings.
function Set-StatusLine {
    $file = Join-Path $HOME '.claude\settings.json'
    $short = Get-Short $file
    $has = (Test-Path -LiteralPath $file) -and (Select-String -LiteralPath $file -Pattern '"statusLine"' -Quiet)
    if ($has) {
        Write-Event 'unchanged' "$short (statusLine already set)"
        return
    }
    if (-not $Wire) {
        Write-Event 'note' "Claude Code isn't set to use ccstatusline yet. Run again with -Wire to add a statusLine entry to $short (backed up first)."
        return
    }
    if (-not (Get-Command ccstatusline -ErrorAction SilentlyContinue)) {
        Write-Event 'warn' "ccstatusline isn't installed, so $short was not changed (npm install -g ccstatusline)"
        return
    }
    if ($DryRun) { Write-Event 'would_add' "statusLine to $short"; return }
    Backup-File $file
    $entry = [pscustomobject]@{ type = 'command'; command = 'ccstatusline' }
    if ((Test-Path -LiteralPath $file) -and (Get-Item -LiteralPath $file).Length -gt 0) {
        $settings = ConvertFrom-Json ([System.IO.File]::ReadAllText($file))
        $settings | Add-Member -NotePropertyName statusLine -NotePropertyValue $entry -Force
    } else {
        $settings = [pscustomobject]@{ statusLine = $entry }
    }
    New-Item -ItemType Directory -Force -Path (Split-Path $file) | Out-Null
    [System.IO.File]::WriteAllText($file, ($settings | ConvertTo-Json -Depth 20) + "`n")
    Write-Event 'added' "statusLine to $short"
}

# The newest Android Studio config folder, if any.
function Get-AndroidDir {
    $base = Join-Path $env:APPDATA 'Google'
    if (-not (Test-Path -LiteralPath $base)) { return $null }
    Get-ChildItem -LiteralPath $base -Directory -Filter 'AndroidStudio*' |
        Sort-Object Name | Select-Object -Last 1 -ExpandProperty FullName
}

# Install android-studio.zip into the Android Studio config folder.
function Install-AndroidStudio {
    $zip = Join-Path $repo 'android-studio.zip'
    $dir = Get-AndroidDir
    if (-not $dir) {
        throw 'No Android Studio config folder found. Open Android Studio once, then close it.'
    }
    if (-not $DryRun -and (Get-Process -Name studio64 -ErrorAction SilentlyContinue)) {
        throw 'Close Android Studio completely first, or it may overwrite these settings.'
    }
    Write-Event 'config' (Get-Short $dir)
    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('dotfiles-as-' + [guid]::NewGuid())
    try {
        Expand-Archive -LiteralPath $zip -DestinationPath $tmp
        $skip = 'IntelliJ IDEA Global Settings', 'installed.txt', '.DS_Store'
        $root = (Get-Item -LiteralPath $tmp).FullName
        foreach ($file in Get-ChildItem -LiteralPath $root -Recurse -File -Force) {
            if ($skip -contains $file.Name) { continue }
            $rel = $file.FullName.Substring($root.Length + 1)
            Install-Config $file.FullName (Join-Path $dir $rel)
        }
        $plugins = Join-Path $root 'installed.txt'
        if (Test-Path -LiteralPath $plugins) {
            Write-Event 'note' 'install these plugins from inside Android Studio:'
            foreach ($line in [System.IO.File]::ReadAllLines($plugins)) {
                if ($line) { Write-Event 'hint' $line }
            }
        }
    } finally {
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
    }
}

# Report what's missing. Installs nothing.
function Show-Check {
    function Test-Font($pattern) {
        $dirs = (Join-Path $env:windir 'Fonts'), (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts')
        foreach ($d in $dirs) {
            if ((Test-Path -LiteralPath $d) -and (Get-ChildItem -LiteralPath $d -Filter "*$pattern*" -ErrorAction SilentlyContinue)) { return $true }
        }
        return $false
    }
    function Write-Check($label, $present, $hint) {
        if ($present) { Write-Host "ok       $label" }
        elseif ($hint) { Write-Host "missing  $label   -> $hint" }
        else { Write-Host "missing  $label   -> see the README" }
    }
    $has = { param($name) [bool](Get-Command $name -ErrorAction SilentlyContinue) }
    Write-Host 'Apps:'
    Write-Check 'Neovim' (& $has nvim) 'winget install Neovim.Neovim'
    Write-Check 'Oh My Posh' (& $has oh-my-posh) 'winget install JanDeDobbeleer.OhMyPosh'
    Write-Check 'herdr' (& $has herdr) $null
    Write-Check 'ccstatusline' (& $has ccstatusline) 'npm install -g ccstatusline'
    Write-Check 'Obsidian' ((Test-Path (Join-Path $env:LOCALAPPDATA 'Obsidian\Obsidian.exe')) -or (Test-Path (Join-Path $env:APPDATA 'obsidian'))) 'winget install Obsidian.Obsidian'
    Write-Check 'Android Studio' ([bool](Get-AndroidDir)) 'winget install Google.AndroidStudio'
    Write-Host 'Fonts:'
    Write-Check 'Meslo Nerd Font' (Test-Font 'Meslo') 'oh-my-posh font install meslo'
    Write-Check 'JetBrainsMono Nerd Font' (Test-Font 'JetBrainsMono') 'oh-my-posh font install jetbrainsmono'
    Write-Host 'Loaded by PowerShell and Claude Code:'
    $profileText = ''
    if (Test-Path -LiteralPath $PROFILE) { $profileText = [System.IO.File]::ReadAllText($PROFILE) }
    $posh = $profileText -like '*oh-my-posh*'
    if ($posh) { Write-Host "ok       $(Get-Short $PROFILE) starts Oh My Posh" }
    else { Write-Host "missing  $(Get-Short $PROFILE) doesn't start Oh My Posh   -> .\install.ps1 -Only powershell" }
    $claude = Join-Path $HOME '.claude\settings.json'
    if ((Test-Path -LiteralPath $claude) -and (Select-String -LiteralPath $claude -Pattern '"statusLine"' -Quiet)) {
        Write-Host 'ok       Claude Code has a statusLine'
    } else {
        Write-Host 'missing  Claude Code has no statusLine   -> .\install.ps1 -Wire -Only ccstatusline'
    }
}

# Count how many times a kind was recorded.
function Get-Count($kind) {
    @($events | Where-Object { $_.StartsWith("$kind`t") }).Count
}

# Print the summary and, after a real run that changed something, save the log.
function Complete-Run {
    $parts = [System.Collections.Generic.List[string]]::new()
    function Add-Part($kind, $label) {
        $n = Get-Count $kind
        if ($n -gt 0) { $parts.Add("$n $label") }
    }
    Write-Host ''
    if ($DryRun) {
        Add-Part 'would_create' 'to create'; Add-Part 'would_replace' 'to replace'
        Add-Part 'would_add' 'to add'; Add-Part 'would_download' 'to download'
        Add-Part 'unchanged' 'unchanged'
        $text = if ($parts.Count) { $parts -join ', ' } else { 'nothing to do' }
        Write-Host "Dry run: $text. Nothing was changed."
        return
    }
    Add-Part 'installed' 'installed'; Add-Part 'replaced' 'replaced'; Add-Part 'added' 'added'
    Add-Part 'downloaded' 'downloaded'; Add-Part 'kept' 'kept'; Add-Part 'skipped' 'skipped'
    Add-Part 'unchanged' 'unchanged (-ShowUnchanged lists them)'; Add-Part 'failed' 'failed'
    $text = if ($parts.Count) { $parts -join ', ' } else { 'nothing to do' }
    Write-Host "Done: $text."
    $changed = (Get-Count 'installed') + (Get-Count 'replaced') + (Get-Count 'added') + (Get-Count 'downloaded')
    if ($changed -gt 0) {
        New-Item -ItemType Directory -Force -Path $backup | Out-Null
        $log = @('dotfiles install log',
                 "date:    $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')",
                 "command: .\install.ps1 $($cmdline -join ' ')",
                 "repo:    $(Get-Short $repo)",
                 '')
        $log += $events | ForEach-Object {
            $kind, $line = $_ -split "`t", 2
            '{0,-14} {1}' -f ($kind -replace '_', ' '), $line
        }
        [System.IO.File]::WriteAllLines((Join-Path $backup 'install.log'), $log)
        if ((Get-Count 'backup') -gt 0) { Write-Host "Backups: $(Get-Short $backup)" }
        Write-Host "Log:     $(Get-Short (Join-Path $backup 'install.log'))"
    }
}

if ($Check) { Show-Check; exit 0 }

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
            Set-StatusLine
        }
        'android-studio' {
            Install-AndroidStudio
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

# Download a release into the cache once per run. Returns its folder, or nothing on failure.
function Get-Release($kind, $id, $source, $version, $sum) {
    if ($script:releases.ContainsKey($id)) { return $script:releases[$id] }
    $script:releases[$id] = $null
    $dir = Join-Path $cache $id
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $url = "https://github.com/$source/releases/download/$version"
    $main = 'main.js'
    if ($kind -eq 'theme') { $main = 'theme.css' }
    try {
        foreach ($file in $main, 'manifest.json') {
            Invoke-WebRequest -UseBasicParsing -Uri "$url/$file" -OutFile (Join-Path $dir $file)
        }
        if ((Get-FileHash -LiteralPath (Join-Path $dir $main) -Algorithm SHA256).Hash -ne $sum) {
            throw 'checksum mismatch, not installed'
        }
        if ($kind -eq 'plugin') {
            try {
                Invoke-WebRequest -UseBasicParsing -Uri "$url/styles.css" -OutFile (Join-Path $dir 'styles.css')
            } catch {
                # Not every plugin has a stylesheet.
                if (-not $_.Exception.Response -or [int]$_.Exception.Response.StatusCode -ne 404) { throw }
            }
        }
        $script:releases[$id] = $dir
    } catch {
        Write-Event 'failed' "$id $version ($($_.Exception.Message))"
        $script:failed = $true
    }
    return $script:releases[$id]
}

# Download the plugins and themes a vault is missing. Never touches installed ones.
function Install-MissingPlugins($path) {
    foreach ($line in [System.IO.File]::ReadAllLines((Join-Path $repo 'obsidian\downloads.txt'))) {
        if (-not $line -or $line.StartsWith('#')) { continue }
        $kind, $id, $source, $version, $sum = $line -split ' '
        $folder = 'plugins'
        $main = 'main.js'
        if ($kind -eq 'theme') { $folder = 'themes'; $main = 'theme.css' }
        $dest = Join-Path $path ".obsidian\$folder\$id"
        if (Test-Path -LiteralPath (Join-Path $dest $main)) { continue }
        if ($DryRun) { Write-Event 'would_download' "$id $version"; continue }
        $dir = Get-Release $kind $id $source $version $sum
        if ($dir) {
            New-Item -ItemType Directory -Force -Path $dest | Out-Null
            Get-ChildItem -LiteralPath $dir -File | Copy-Item -Destination $dest -Force
            Write-Event 'downloaded' "$id $version"
        }
    }
}

function Install-Vault($path) {
    Write-Event 'vault' (Get-Short $path)
    $source = (Get-Item -LiteralPath (Join-Path $repo 'obsidian')).FullName
    foreach ($file in Get-ChildItem -LiteralPath $source -Recurse -File -Filter *.json) {
        $rel = $file.FullName.Substring($source.Length + 1)
        $dest = Join-Path (Join-Path $path '.obsidian') $rel
        if ($rel -eq 'community-plugins.json') {
            Install-Plugins $file.FullName $dest
        } elseif ($rel -eq 'types.json' -and (Test-Path -LiteralPath $dest)) {
            # Property types belong to the vault's own notes, so never replace them.
            Write-Event 'kept' (Get-Short $dest)
        } else {
            Install-Config $file.FullName $dest
        }
    }
    if (-not $NoPlugins) { Install-MissingPlugins $path }
}

$releases = @{}
$failed = $false
$cache = Join-Path ([System.IO.Path]::GetTempPath()) ('dotfiles-' + [guid]::NewGuid())
# Windows PowerShell 5.1 needs TLS 1.2 turned on, and its progress bar slows downloads.
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$ProgressPreference = 'SilentlyContinue'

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
            Write-Event 'skipped' "$(Get-Short $path) (not found)"
        }
    }
}

if (Test-Path -LiteralPath $cache) { Remove-Item -LiteralPath $cache -Recurse -Force }
if ($failed) {
    Write-Event 'warn' 'Some downloads failed. Run this again, or install those from inside Obsidian.'
    Complete-Run
    exit 1
}
Complete-Run
