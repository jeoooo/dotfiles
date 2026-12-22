# dotfiles

My terminal, editor and app configs for macOS, Linux and Windows.

## Install

macOS / Linux:

```sh
git clone https://github.com/jeoooo/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh --dry-run   # preview
./install.sh             # install everything for this OS
./install.sh nvim herdr  # or only some of it
```

Windows (PowerShell 7.2+ recommended, 5.1 minimum; see [versions](#powershell-versions)):

```powershell
git clone https://github.com/jeoooo/dotfiles.git $HOME\dotfiles
cd $HOME\dotfiles
.\install.ps1 -DryRun            # preview
.\install.ps1                    # install everything for Windows
.\install.ps1 -Only nvim,herdr   # or only some of it
```

`install.ps1` has not been tested on Windows yet, so start with `-DryRun`.

Configs are copied, not linked, so later edits don't sync back to this repo.
Anything replaced is moved to `~/.dotfiles-backup/<timestamp>/` first. The
scripts install configs only, not the apps themselves.

## Install with an AI agent (macOS)

Paste this into Claude Code, or any AI agent that can run terminal commands on
your Mac:

```text
Set up this Mac with my dotfiles from https://github.com/jeoooo/dotfiles

1. Clone the repo to ~/dotfiles. If it's already there, pull the latest instead,
   and stop and tell me if it has uncommitted changes.
2. Read README.md and install.sh before running anything.
3. Check which of these are missing: Ghostty, Neovim, Oh My Posh, herdr,
   ccstatusline, LinearMouse, and the Meslo and JetBrainsMono Nerd Fonts. List
   them and ask which ones I want. Install those with Homebrew where possible,
   otherwise from the official links in the README.
4. Run ./install.sh --dry-run, tell me what would be created or replaced, and
   wait for my OK before running ./install.sh.
5. If ~/.zshrc doesn't load Oh My Posh, show me the line from the README and ask
   before adding it.
6. Ask if I want the Obsidian settings and for which vault. Have me close
   Obsidian first, then run ./install.sh --vault "<path>".
7. Give me the README steps for VS Code and Android Studio to do by hand.
8. Run ./install.sh --dry-run again to confirm everything is unchanged, then
   tell me what you installed, what you skipped, and where the backups are.

Don't delete anything, don't use sudo without asking, and don't commit or push.
```

The agent uses the same `install.sh`, so anything it replaces is backed up to
`~/.dotfiles-backup/`. Review each command before you approve it.

## PowerShell versions

Windows comes with Windows PowerShell 5.1. PowerShell 7 is a separate install
that runs alongside it. Check yours with `$PSVersionTable.PSVersion`.

| | Windows PowerShell 5.1 | PowerShell 7 |
|---|---|---|
| Command | `powershell` | `pwsh` |
| Profile folder | `Documents\WindowsPowerShell` | `Documents\PowerShell` |
| Default script policy on Windows PCs | `Restricted` (scripts blocked) | `RemoteSigned` |
| `install.ps1` | Written for it | Written for it |
| Neovim shell commands | May show a `$PSStyle` error | Needs 7.2 or later |

- **Use both?** Run `install.ps1` once in each. It installs the profile only for
  the version that runs it.
- **5.1 says running scripts is disabled?** Allow them for the current window,
  then run the installer again:

  ```powershell
  Set-ExecutionPolicy -Scope Process RemoteSigned
  ```

  The profile is a script too, so to load it in every new window:

  ```powershell
  Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
  ```

- **Older than 5.1** isn't supported.
- **Get PowerShell 7:** `winget install --id Microsoft.PowerShell --source winget`,
  or see [Microsoft's install guide](https://learn.microsoft.com/powershell/scripting/install/installing-powershell-on-windows).

## Fonts

The prompt and editors need Nerd Fonts, which aren't bundled here.

| Font | Used by | Download |
|---|---|---|
| Meslo (MesloLGS, MesloLGM) | Ghostty, VS Code terminal | [Meslo.zip](https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Meslo.zip) |
| JetBrainsMono | VS Code editor | [JetBrainsMono.zip](https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip) |

Oh My Posh can also install them:

```sh
oh-my-posh font install meslo
oh-my-posh font install jetbrainsmono
```

More: [Nerd Fonts downloads](https://www.nerdfonts.com/font-downloads) ·
[Oh My Posh font docs](https://ohmyposh.dev/docs/installation/fonts)

## What's here

| Folder | App | macOS | Linux | Windows | Installed by script |
|---|---|---|---|---|---|
| `ghostty` | [Ghostty](https://ghostty.org) | ✅ | ✅ | – | Yes |
| `nvim` | [Neovim](https://neovim.io) with [LazyVim](https://www.lazyvim.org) | ✅ | ✅ | ✅ | Yes |
| `oh-my-posh` | [Oh My Posh](https://ohmyposh.dev) prompt | ✅ | ✅ | ✅ | Yes |
| `herdr` | [herdr](https://herdr.dev) | ✅ | ✅ | ✅ | Yes |
| `ccstatusline` | Claude Code status line | ✅ | ✅ | ✅ | Yes |
| `linearmouse` | [LinearMouse](https://linearmouse.app) | ✅ | – | – | Yes |
| `powershell` | PowerShell 5.1 / 7 profile | – | – | ✅ | Yes |
| `obsidian` | [Obsidian](https://obsidian.md) | ✅ | ✅ | ✅ | With a vault path |
| `vscode` | VS Code profile | ✅ | ✅ | ✅ | No, import it |
| `android-studio` | Android Studio | ✅ | ✅ | ✅ | No, copy it |

### Obsidian

Close Obsidian, then pass the vault:

```sh
./install.sh --vault "/path/to/vault"
```

```powershell
.\install.ps1 -Vault "C:\path\to\vault"
```

Plugin code and the Minimal theme aren't included. Install them from inside
Obsidian; `obsidian/community-plugins.json` lists the plugins.

### VS Code

Open the Profiles editor, choose **Import Profile**, and pick
`vscode/jeooo.code-profile`. It was exported on Windows, so change the Live
Server browser path on macOS and Linux.

### Android Studio

Close Android Studio and copy the folders in `android-studio` into its
[configuration directory](https://developer.android.com/studio/intro/studio-config).
Back up that directory first. `installed.txt` lists the plugins.

### Oh My Posh on macOS / Linux

Add this to `~/.zshrc` (for bash, use `init bash` in `~/.bashrc`):

```sh
eval "$(oh-my-posh init zsh --config "$HOME/.config/oh-my-posh/config.json")"
```

## Archived repos

These configs used to have their own repos. They're archived and read-only now,
and this repo replaces them.

| Archived repo | Now in | Only in the old repo |
|---|---|---|
| [jeooo-vscode-settings](https://github.com/jeoooo/jeooo-vscode-settings) | [`vscode`](vscode) | – |
| [obsidian-settings](https://github.com/jeoooo/obsidian-settings) | [`obsidian`](obsidian) | Plugin and theme code |
| [pwsh-config](https://github.com/jeoooo/pwsh-config) | [`powershell`](powershell), [`oh-my-posh`](oh-my-posh) | – |
| [jeoooo-lazyvim](https://github.com/jeoooo/jeoooo-lazyvim) | [`nvim`](nvim) | Commit history |
| herdr-config (private) | [`herdr`](herdr) | – |
| jeooo-android-studio-settings (private) | [`android-studio`](android-studio) | Full settings export |
