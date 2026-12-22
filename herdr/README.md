# herdr-config

My [herdr](https://herdr.dev) config, cross-platform.

- `config.toml` is the shared base (theme, UI, toasts). It sets no shell.
- **Windows:** run `install.ps1`. It uses `pwsh` (PowerShell 7+) if installed, otherwise `powershell.exe` (5.1), and writes `default_shell` into `%APPDATA%\herdr\config.toml`.
- **Linux/macOS:** run `./install.sh`. It leaves `default_shell` unset so herdr uses `$SHELL` (fish on CachyOS).
