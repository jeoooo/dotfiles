# Windows installer: copies config.toml, picks pwsh (7+) if installed, else Windows PowerShell 5.1.
$dest = Join-Path $env:APPDATA 'herdr'
New-Item -ItemType Directory -Force $dest | Out-Null
$shell = if (Get-Command pwsh -ErrorAction SilentlyContinue) { 'pwsh' } else { 'powershell.exe' }
$cfg = (Get-Content "$PSScriptRoot\config.toml" -Raw).TrimEnd() + "`n`n[terminal]`ndefault_shell = `"$shell`"`n"
Set-Content -Path "$dest\config.toml" -Value $cfg -NoNewline
Write-Host "Default shell: $shell"
herdr config check
herdr server reload-config
