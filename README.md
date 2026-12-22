# dotfiles

My terminal, editor and app configs for macOS, Linux and Windows.

## Install

Install the apps and [fonts](#fonts) you want first, then the configs.

macOS / Linux:

```sh
git clone https://github.com/jeoooo/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh --dry-run      # preview
./install.sh                # terminal and editor configs
./install.sh nvim herdr     # or only some of them
./install.sh --all-vaults   # Obsidian settings, plugins and theme
./install.sh --check        # list missing apps, plugins and fonts (installs nothing)
./install.sh --wire         # also add the zsh, Oh My Posh and ccstatusline lines
                            # to ~/.zshrc and ~/.claude/settings.json (backed up)
./install.sh android-studio # Android Studio settings (close it first)
./install.sh --verbose      # also list the files that are already up to date
```

Names: `ghostty`, `zsh`, `nvim`, `oh-my-posh`, `herdr`, `ccstatusline`,
`linearmouse` (macOS only), and `android-studio`, which you have to name.

Windows (PowerShell 7.2+ recommended, 5.1 minimum; see [versions](#powershell-versions)):

```powershell
git clone https://github.com/jeoooo/dotfiles.git $HOME\dotfiles
cd $HOME\dotfiles
.\install.ps1 -DryRun            # preview
.\install.ps1                    # terminal and editor configs
.\install.ps1 -Only nvim,herdr   # or only some of them
.\install.ps1 -AllVaults         # Obsidian settings, plugins and theme
.\install.ps1 -Check             # list missing apps and fonts (installs nothing)
.\install.ps1 -Wire              # also add the ccstatusline statusLine to
                                 # ~\.claude\settings.json (backed up)
.\install.ps1 -Only android-studio   # Android Studio settings (close it first)
.\install.ps1 -ShowUnchanged     # also list the files that are already up to date
```

Names: `nvim`, `oh-my-posh`, `powershell`, `herdr`, `ccstatusline`, and
`android-studio`, which you have to name.

`install.ps1` has not been tested on Windows yet, so start with `-DryRun`.

Some things need extra steps:

- **Obsidian:** open your vaults once, then close Obsidian before installing. Add
  `--dry-run` or `-DryRun` to preview. See [Obsidian](#obsidian).
- **zsh and Oh My Posh on macOS and Linux:** add a line for each to your shell
  config, or add `--wire` to have the script add them (backed up first). See
  [zsh](#zsh) and [Oh My Posh](#oh-my-posh-on-macos--linux).
- **ccstatusline:** the config only sets how the status line looks. Claude Code
  needs a `statusLine` entry in `~/.claude/settings.json`, which `--wire` (`-Wire`
  on Windows) adds.
- **Android Studio:** `./install.sh android-studio` (`.\install.ps1 -Only
  android-studio` on Windows) installs its settings. Or see
  [Android Studio](#android-studio).
- **VS Code:** the scripts don't install it. See [VS Code](#vs-code).

Configs are copied, not linked, so later edits don't sync back to this repo.
Anything replaced is moved to `~/.dotfiles-backup/<timestamp>/` first. The
scripts install configs and Obsidian plugins, not the apps themselves.

Each real run ends with a summary and saves `install.log` in that backup folder.
It lists what changed and where every replaced file went.

## Install with an AI agent

Works on macOS, Linux and Windows. Paste this into Claude Code, or any AI agent
that can run terminal commands on your computer:

```text
Set up this computer with my dotfiles from https://github.com/jeoooo/dotfiles

FIRST, before any other action, check which operating system this is, using
read-only commands. Don't clone, install or change anything until you've told me
the OS and version, the shell I use (on Windows, the PowerShell versions
installed; on Linux, the distro and package manager), and which column below
applies. If it's WSL, ask whether I want to set up Linux or Windows. If it's
none of these, or you aren't sure, stop and ask.

                 macOS          Linux                  Windows
Script           ./install.sh   ./install.sh           .\install.ps1
Preview option   --dry-run      --dry-run              -DryRun
All vaults       --all-vaults   --all-vaults           -AllVaults
One vault        --vault PATH   --vault PATH           -Vault PATH
Install apps     Homebrew       distro's own manager   winget
Skip             PowerShell     PowerShell profile,    Ghostty, zsh,
                 profile        LinearMouse            LinearMouse

Then use only the column for this OS:

1. Clone the repo to "dotfiles" in my home folder. If it's already there, pull
   the latest instead, and stop and tell me if it has uncommitted changes.
2. Read README.md and this OS's install script before running anything.
3. Check which of these are missing (run ./install.sh --check, or
   .\install.ps1 -Check on Windows), leaving out the ones to skip: Ghostty,
   Neovim, Oh My Posh, herdr, ccstatusline, LinearMouse, Obsidian, the zsh
   plugins zsh-autosuggestions and zsh-syntax-highlighting (if I use zsh), and
   the Meslo and JetBrainsMono Nerd Fonts. List them and ask which ones I want. Install
   those with the package manager above where possible, otherwise from the
   official links in the README.
4. Install configs only for apps I have or chose in step 3, by passing their
   names to the script (on Windows, with -Only). On Windows, include
   "powershell". Preview first, tell me what would be created or replaced, and
   wait for my OK before running it for real.
   On Windows, if scripts are blocked, ask before running
   "Set-ExecutionPolicy -Scope Process RemoteSigned". If I use both PowerShell
   5.1 and 7, offer to run the script in each.
5. On macOS and Linux, if my shell doesn't load Oh My Posh or the zsh file from
   step 4 yet, show me the lines from the README for my shell and which file they
   go in, and ask before adding them (./install.sh --wire does it, with a
   backup). The zsh file goes last. If I chose ccstatusline, check that
   ~/.claude/settings.json has a statusLine and offer to add it the same way
   (-Wire on Windows). On Windows, the script already sets up the shell.
6. If I have or chose Obsidian, ask if I want its settings, and whether to
   download the missing plugins and theme too (--no-plugins, or -NoPlugins on
   Windows, skips them). If yes:
   a. If Obsidian has never been opened here, have me open it and create or open
      each of my vaults first, so the script can find them.
   b. Have me close Obsidian completely, including from the menu bar or tray.
   c. Preview for all my vaults, unless I name just one. Tell me what would be
      replaced and downloaded in each, and wait for my OK before running it.
   d. Remind me to allow community plugins the first time I open each vault.
7. Give me the README steps for VS Code to do by hand. For Android Studio, offer
   the script's android-studio option (-Only android-studio on Windows), with a
   preview first and Android Studio closed.
8. Run the same previews again, including the Obsidian one if I used it, to
   confirm nothing is left to change. Then tell me what you installed, what you
   skipped, and where the backups are.

If a script fails, stop and show me the error instead of working around it.
Don't delete anything, don't use sudo or administrator rights without asking,
and don't commit or push.
```

The agent uses the same install scripts, so anything it replaces is backed up to
`~/.dotfiles-backup/`. Review each command before you approve it. The scripts
have only been tested on macOS so far.

## Updating

### Update with an AI agent

Paste this into Claude Code, or any AI agent that can run terminal commands on
your computer. To do it yourself, use the commands in the sections below.

```text
Help me update my dotfiles. The repo is https://github.com/jeoooo/dotfiles and
my clone should be in "dotfiles" in my home folder.

FIRST, before any other action, check which operating system this is, using
read-only commands, and tell me. Use install.sh on macOS and Linux, and
install.ps1 on Windows. If it's WSL, ask which one I mean. If you aren't sure,
stop and ask.

Then, still without changing any files:

1. If the clone is missing, stop and offer the setup prompt from the README.
2. Read the Updating section of README.md and this OS's install script.
3. Run git fetch and git status. Tell me about uncommitted changes, unpushed
   commits, and anything new on GitHub.
4. Compare my installed configs with the repo, including my Obsidian vaults. For
   each difference, show me what changed and which side looks newer, using the
   content and git history as well as file dates. If you can't tell, say so. Also
   run the script's check option (--check, or -Check on Windows), preview
   android-studio, and tell me what's missing or not wired up.
5. Ask what I want for each one: install the repo's version here, save this
   computer's version to the repo, or leave it alone.

To install the repo's version:
- Pull first. If there are uncommitted changes or a conflict, stop and ask.
- Preview only the configs I chose, and wait for my OK before installing them.
- Have me close Obsidian completely before changing any vault.

To save this computer's version to the repo:
- Copy only the configs I chose. Never copy ~/.zshrc, logs, session files, chat
  history or a .git folder.
- The repo is public. Check the changes for passwords, tokens, API keys, email
  addresses, personal paths and work details. Tell me what you find without
  printing any secret, and leave it out.
- Show me the full diff, the commit message, and the git name, email and GitHub
  account you'll use. Wait for my OK before committing, and ask again before
  pushing.

Finish by checking everything matches, then tell me what changed, what you left
alone, and where the backups are.

Don't update apps or plugins unless I ask. If something fails, stop and show me
the error. Don't delete anything, force-push, rewrite git history, or use sudo or
administrator rights without asking.
```

### Get the latest configs

```sh
cd ~/dotfiles
git pull
./install.sh --dry-run                # preview
./install.sh
./install.sh --all-vaults --dry-run   # preview Obsidian
./install.sh --all-vaults             # with Obsidian closed
```

On Windows, use `.\install.ps1` with `-DryRun` and `-AllVaults`.

This replaces changes you made on this computer but didn't save to the repo. The
old files go to `~/.dotfiles-backup/`.

### Save a change to the repo

Either edit the file in `~/dotfiles` and run the installer, or change the app's
settings as usual and copy the file back. From `~/dotfiles` on macOS or Linux:

| Config | Copy it back with |
|---|---|
| Ghostty | `cp ~/.config/ghostty/config ghostty/` |
| zsh | `cp ~/.config/zsh/dotfiles.zsh zsh/` |
| Neovim | `rsync -a --exclude .git ~/.config/nvim/ nvim/` |
| Oh My Posh | `cp ~/.config/oh-my-posh/config.json oh-my-posh/` |
| herdr | `cp ~/.config/herdr/config.toml herdr/` |
| ccstatusline | `cp ~/.config/ccstatusline/settings.json ccstatusline/` |
| LinearMouse | `cp ~/.config/linearmouse/linearmouse.json linearmouse/` |
| Obsidian plugin | `cp "VAULT/.obsidian/plugins/ID/data.json" obsidian/plugins/ID/` |

Then check the changes and push them:

```sh
git diff
git add -A
git commit -m "Update Ghostty config"
git push
```

This repo is public. Read the diff for tokens, API keys, email addresses and work
details before you commit. In particular:

- **VS Code:** export the profile again from the Profiles editor and replace
  `vscode/jeooo.code-profile`. Leave out **UI State**, which includes chat history.
- **Android Studio:** zip only the settings folders already in
  `android-studio.zip` (`options`, `codestyles`, `colors`, `inspection`), and keep
  the empty `IntelliJ IDEA Global Settings` file at its root, which Android
  Studio's import looks for. A full export includes your account email and
  project paths.
- **zsh:** keep private settings in `~/.zshrc`, which isn't in this repo.

### Update apps and plugins

- **Apps:** `brew upgrade` on macOS, `winget upgrade --all` on Windows, or your
  Linux package manager.
- **Neovim plugins:** run `:Lazy update`, then copy the config back as above to
  save the new `lazy-lock.json`.
- **Obsidian plugins:** update them inside Obsidian. The installer never changes
  plugins you already have.

New computers get the Obsidian versions listed in `obsidian/downloads.txt`. To
change one, edit its version and checksum. Get the checksum from the release,
because Obsidian changes the file when it installs it:

```sh
curl -fsSL https://github.com/OWNER/REPO/releases/download/VERSION/main.js | shasum -a 256
```

To add a plugin, add a line there and its ID to `obsidian/community-plugins.json`.

### Undo an update

Copy the old file back from `~/.dotfiles-backup/<timestamp>/`, which keeps the
full original path. The `install.log` in that folder lists each file the run
replaced and where the old copy went. To go back to an older version in the repo, use `git log` and
`git revert`.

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
| `zsh` | zsh plugins, `cls` and `yt-dlp` shortcuts | ✅ | ✅ | – | Yes |
| `nvim` | [Neovim](https://neovim.io) with [LazyVim](https://www.lazyvim.org) | ✅ | ✅ | ✅ | Yes |
| `oh-my-posh` | [Oh My Posh](https://ohmyposh.dev) prompt | ✅ | ✅ | ✅ | Yes |
| `herdr` | [herdr](https://herdr.dev) | ✅ | ✅ | ✅ | Yes |
| `ccstatusline` | Claude Code status line | ✅ | ✅ | ✅ | Yes |
| `linearmouse` | [LinearMouse](https://linearmouse.app) | ✅ | – | – | Yes |
| `powershell` | PowerShell 5.1 / 7 profile | – | – | ✅ | Yes |
| `obsidian` | [Obsidian](https://obsidian.md) | ✅ | ✅ | ✅ | With `--all-vaults` or `--vault` |
| `vscode` | VS Code profile | ✅ | ✅ | ✅ | No, import it |
| `android-studio.zip` | Android Studio | ✅ | ✅ | ✅ | With `android-studio`, or import it |

### zsh

`zsh/dotfiles.zsh` has the `cls` shortcut, `ytdlpmp4` and `ytdlpmp3`, and loads
two plugins if they're installed:

- [zsh-autosuggestions](https://github.com/zsh-users/zsh-autosuggestions)
- [zsh-syntax-highlighting](https://github.com/zsh-users/zsh-syntax-highlighting)

On macOS, install them with Homebrew. On Linux, use your package manager:

```sh
brew install zsh-autosuggestions zsh-syntax-highlighting
```

`./install.sh --wire zsh` adds this line to `~/.zshrc`, backing it up first. To do
it yourself, add it at the end:

```sh
source "$HOME/.config/zsh/dotfiles.zsh"
```

PowerShell has `cls` built in, and its profile here has the same `yt-dlp`
shortcuts.

### Obsidian

Obsidian keeps settings per vault. Close Obsidian, then apply them to every
vault it knows about, or to just one:

```sh
./install.sh --all-vaults
./install.sh --vault "/path/to/vault"
```

```powershell
.\install.ps1 -AllVaults
.\install.ps1 -Vault "C:\path\to\vault"
```

Vaults keep any extra plugins they have enabled and their own property types.
Other settings in `obsidian` are replaced, with a backup. Run it again after
creating a new vault.

Plugins and the Minimal theme are downloaded from their GitHub releases if a
vault doesn't have them. `obsidian/downloads.txt` pins each version and its
checksum. Plugins you already have aren't touched; update them from inside
Obsidian. To skip the downloads, add `--no-plugins` (`-NoPlugins` on Windows).

The first time you open a vault, Obsidian may ask you to allow community
plugins. All the listed plugins are enabled, including Tray, which opens Obsidian
at login and keeps it running in the background.

### VS Code

Open the Profiles editor, choose **Import Profile**, and pick
`vscode/jeooo.code-profile`. It was exported on Windows, so change the Live
Server browser path on macOS and Linux.

### Android Studio

In Android Studio, choose **File → Manage IDE Settings → Import Settings** and
pick `android-studio.zip`. Or unzip it and copy the folders into its
[configuration directory](https://developer.android.com/studio/intro/studio-config)
with Android Studio closed. Back up that directory first. `installed.txt` inside
the zip lists the plugins.

`./install.sh android-studio` (`.\install.ps1 -Only android-studio` on Windows)
does the copy for you. It previews with `--dry-run`, backs up what it replaces
and refuses to run while Android Studio is open. Install the plugins from inside Android Studio.

### Oh My Posh on macOS / Linux

Add this to `~/.zshrc` (for bash, use `init bash` in `~/.bashrc`):

```sh
eval "$(oh-my-posh init zsh --config "$HOME/.config/oh-my-posh/config.json")"
```

For fish, add this to `~/.config/fish/config.fish`:

```fish
oh-my-posh init fish --config "$HOME/.config/oh-my-posh/config.json" | source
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
| jeooo-android-studio-settings (private) | [`android-studio.zip`](android-studio.zip) | Full settings export |
