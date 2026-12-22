#!/bin/sh
# macOS/Linux installer. Copies configs into place; anything it replaces is
# moved to ~/.dotfiles-backup/<timestamp>/ first. Run with --help for usage.
set -eu

repo=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
config="${XDG_CONFIG_HOME:-$HOME/.config}"
backup="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)-$$"
dry=0
vault=
all_vaults=0
plugins=1
check=0
wire=0
picked=

usage() {
  cat <<'USAGE'
Usage: ./install.sh [--dry-run] [--wire] [--vault PATH | --all-vaults] [--no-plugins] [name ...]
       ./install.sh --check

Names: ghostty zsh nvim oh-my-posh herdr ccstatusline linearmouse android-studio
With no names, installs all of them except android-studio, which you must name
(linearmouse on macOS only). android-studio installs android-studio.zip into the
newest Android Studio config folder; close Android Studio first.

  --check        list missing apps, plugins and fonts with install commands,
                 and whether your shell and Claude Code use these configs.
                 Installs nothing.
  --wire         also edit ~/.zshrc (zsh and oh-my-posh lines) and
                 ~/.claude/settings.json (ccstatusline), backing each up first.
                 Without it, you only get a note.
  --dry-run      show what would change without changing anything
  --vault PATH   install the Obsidian settings into this vault
                 (on its own, installs only those)
  --all-vaults   the same, for every vault Obsidian knows about
  --no-plugins   don't download missing Obsidian plugins and themes
USAGE
}

while [ $# -gt 0 ]; do
  case $1 in
    --dry-run) dry=1 ;;
    --vault)
      [ $# -ge 2 ] || { echo "--vault needs a path" >&2; exit 2; }
      vault=$2; shift ;;
    --all-vaults) all_vaults=1 ;;
    --no-plugins) plugins=0 ;;
    --check) check=1 ;;
    --wire) wire=1 ;;
    -h|--help) usage; exit 0 ;;
    ghostty|zsh|nvim|oh-my-posh|herdr|ccstatusline|linearmouse|android-studio) picked="$picked $1" ;;
    *) echo "Unknown option or name: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

if [ -n "$vault" ]; then
  if [ ! -d "$vault/.obsidian" ]; then
    echo "Not an Obsidian vault (no .obsidian folder): $vault" >&2
    exit 2
  fi
  vault=$(CDPATH= cd -- "$vault" && pwd)
fi

# put SOURCE DEST: copy a file or folder, backing up whatever is at DEST.
put() {
  if [ -e "$2" ] && diff -rq -x .git "$1" "$2" >/dev/null 2>&1; then
    echo "unchanged  $2"
    return
  fi
  if [ "$dry" = 1 ]; then
    if [ -e "$2" ] || [ -L "$2" ]; then
      echo "would replace  $2"
    else
      echo "would create   $2"
    fi
    return
  fi
  if [ -e "$2" ] || [ -L "$2" ]; then
    saved="$backup/${2#/}"
    mkdir -p "$(dirname "$saved")"
    mv "$2" "$saved"
    echo "backed up  $2 -> $saved"
  fi
  mkdir -p "$(dirname "$2")"
  cp -R "$1" "$2"
  echo "installed  $2"
}

# backup_file FILE: copy FILE into the backup folder (it stays in place).
backup_file() {
  [ -e "$1" ] || return 0
  saved="$backup/${1#/}"
  # Keep the first copy: it's the original, later ones include this run's edits.
  if [ -e "$saved" ]; then return 0; fi
  mkdir -p "$(dirname "$saved")"
  cp -p "$1" "$saved"
  echo "backed up  $1 -> $saved"
}

# add_line FILE PATTERN LINE: append LINE to FILE unless PATTERN is already in it.
add_line() {
  if grep -qsF -e "$2" "$1"; then echo "unchanged  $1 (already has it)"; return; fi
  if [ "$dry" = 1 ]; then echo "would add to $1: $3"; return; fi
  backup_file "$1"
  if [ -s "$1" ] && [ -n "$(tail -c1 "$1")" ]; then echo >> "$1"; fi
  printf '%s\n' "$3" >> "$1"
  echo "added      to $1: $3"
}

# wire_statusline: point Claude Code at ccstatusline, keeping its other settings.
wire_statusline() {
  f="$HOME/.claude/settings.json"
  if [ -e "$f" ] && grep -q '"statusLine"' "$f"; then
    echo "unchanged  $f (statusLine already set)"
    return
  fi
  if [ "$wire" = 0 ]; then
    echo "note: Claude Code isn't set to use ccstatusline yet. Run again with --wire to"
    echo "      add a statusLine entry to $f (backed up first)."
    return
  fi
  if ! command -v ccstatusline >/dev/null 2>&1; then
    echo "note: ccstatusline isn't installed, so $f was not changed (npm install -g ccstatusline)"
    return
  fi
  if ! command -v python3 >/dev/null 2>&1; then
    echo "note: python3 is needed to edit $f. Add this entry yourself:"
    echo '  "statusLine": {"type": "command", "command": "ccstatusline"}'
    return
  fi
  if [ "$dry" = 1 ]; then echo "would add statusLine to $f"; return; fi
  backup_file "$f"
  python3 -I - "$f" <<'PY'
import json, os, sys
p = sys.argv[1]
d = json.load(open(p)) if os.path.exists(p) and os.path.getsize(p) else {}
d["statusLine"] = {"type": "command", "command": "ccstatusline"}
os.makedirs(os.path.dirname(p), exist_ok=True)
json.dump(d, open(p, "w"), indent=2)
open(p, "a").write("\n")
PY
  echo "added      statusLine to $f"
}

# android_dir: print the newest Android Studio config folder, if any.
android_dir() {
  found=
  for base in "$HOME/Library/Application Support/Google" "$config/Google"; do
    for d in "$base"/AndroidStudio*; do
      if [ -d "$d" ]; then found=$d; fi
    done
  done
  printf '%s' "$found"
}

app_present() {
  for d in /Applications "$HOME/Applications"; do
    if [ -d "$d/$1.app" ]; then return 0; fi
  done
  [ -n "${2:-}" ] && command -v "$2" >/dev/null 2>&1
}

plugin_present() {
  for d in /opt/homebrew/share /usr/local/share /home/linuxbrew/.linuxbrew/share \
           /usr/share/zsh/plugins /usr/share; do
    if [ -r "$d/$1/$1.zsh" ]; then return 0; fi
  done
  return 1
}

font_present() {
  ls "$HOME/Library/Fonts" /Library/Fonts "$HOME/.local/share/fonts" /usr/share/fonts \
    2>/dev/null | grep -qi "$1"
}

# check_apps: report what's missing. Installs nothing.
check_apps() {
  mac=0
  if [ "$(uname)" = Darwin ]; then mac=1; fi
  # chk LABEL BREW-COMMAND TEST...
  chk() {
    label=$1; hint=$2; shift 2
    if "$@"; then
      echo "ok       $label"
    elif [ "$mac" = 1 ] && [ -n "$hint" ]; then
      echo "missing  $label   -> $hint"
    else
      echo "missing  $label   -> see the README"
    fi
  }
  has() { command -v "$1" >/dev/null 2>&1; }
  echo "Apps and plugins:"
  chk Ghostty "brew install --cask ghostty" app_present Ghostty ghostty
  chk Neovim "brew install neovim" has nvim
  chk "Oh My Posh" "brew install oh-my-posh" has oh-my-posh
  chk herdr "brew install herdr" has herdr
  chk ccstatusline "npm install -g ccstatusline" has ccstatusline
  if [ "$mac" = 1 ]; then
    chk LinearMouse "brew install --cask linearmouse" app_present LinearMouse
  fi
  chk Obsidian "brew install --cask obsidian" app_present Obsidian obsidian
  chk "Android Studio" "brew install --cask android-studio" app_present "Android Studio"
  chk zsh-autosuggestions "brew install zsh-autosuggestions" plugin_present zsh-autosuggestions
  chk zsh-syntax-highlighting "brew install zsh-syntax-highlighting" plugin_present zsh-syntax-highlighting
  echo "Fonts:"
  chk "Meslo Nerd Font" "brew install --cask font-meslo-lg-nerd-font" font_present meslo
  chk "JetBrainsMono Nerd Font" "brew install --cask font-jetbrains-mono-nerd-font" font_present jetbrainsmono
  echo "Loaded by your shell and Claude Code:"
  if grep -qs 'zsh/dotfiles.zsh' "$HOME/.zshrc"; then echo "ok       ~/.zshrc loads dotfiles.zsh"
  else echo "missing  ~/.zshrc doesn't load dotfiles.zsh   -> ./install.sh --wire zsh"; fi
  if grep -qs 'oh-my-posh init' "$HOME/.zshrc" "$HOME/.bashrc"; then echo "ok       shell starts Oh My Posh"
  else echo "missing  shell doesn't start Oh My Posh   -> ./install.sh --wire oh-my-posh"; fi
  if grep -qs '"statusLine"' "$HOME/.claude/settings.json"; then echo "ok       Claude Code has a statusLine"
  else echo "missing  Claude Code has no statusLine   -> ./install.sh --wire ccstatusline"; fi
}

if [ "$check" = 1 ]; then check_apps; exit 0; fi

if [ -z "$picked" ] && [ -z "$vault" ] && [ "$all_vaults" = 0 ]; then
  picked="ghostty zsh nvim oh-my-posh herdr ccstatusline"
  if [ "$(uname)" = Darwin ]; then picked="$picked linearmouse"; fi
fi

for name in $picked; do
  case $name in
    ghostty)
      put "$repo/ghostty/config" "$config/ghostty/config"
      put "$repo/ghostty/themes/campbell" "$config/ghostty/themes/campbell"
      old="$HOME/Library/Application Support/com.mitchellh.ghostty"
      for f in "$old/config" "$old/config.ghostty"; do
        if [ -e "$f" ]; then
          echo "note: Ghostty may also load $f, which can override this config"
        fi
      done ;;
    zsh)
      put "$repo/zsh/dotfiles.zsh" "$HOME/.config/zsh/dotfiles.zsh"
      if [ "$wire" = 1 ]; then
        add_line "$HOME/.zshrc" 'zsh/dotfiles.zsh' 'source "$HOME/.config/zsh/dotfiles.zsh"'
      elif ! grep -qs 'zsh/dotfiles.zsh' "$HOME/.zshrc"; then
        echo "note: to load it, add this at the end of ~/.zshrc (or run again with --wire):"
        echo '  source "$HOME/.config/zsh/dotfiles.zsh"'
      fi ;;
    nvim) put "$repo/nvim" "$config/nvim" ;;
    oh-my-posh)
      put "$repo/oh-my-posh/config.json" "$HOME/.config/oh-my-posh/config.json"
      if grep -qs 'oh-my-posh init' "$HOME/.zshrc" "$HOME/.bashrc"; then
        :
      elif [ "$wire" = 1 ]; then
        add_line "$HOME/.zshrc" 'oh-my-posh init' 'eval "$(oh-my-posh init zsh --config "$HOME/.config/oh-my-posh/config.json")"'
      else
        echo "note: add this to ~/.zshrc (for bash, use 'init bash' in ~/.bashrc), or run again with --wire:"
        echo '  eval "$(oh-my-posh init zsh --config "$HOME/.config/oh-my-posh/config.json")"'
      fi ;;
    herdr) put "$repo/herdr/config.toml" "$config/herdr/config.toml" ;;
    ccstatusline)
      put "$repo/ccstatusline/settings.json" "$HOME/.config/ccstatusline/settings.json"
      wire_statusline ;;
    android-studio)
      zip="$repo/android-studio.zip"
      dir=$(android_dir)
      if [ -z "$dir" ]; then
        echo "No Android Studio config folder found. Open Android Studio once, then close it." >&2
        exit 1
      fi
      if ! command -v unzip >/dev/null 2>&1; then
        echo "unzip is needed to read android-studio.zip" >&2
        exit 1
      fi
      if [ "$dry" = 0 ] && pgrep -f 'Android Studio.app/Contents/MacOS/studio|android-studio/bin/studio' >/dev/null 2>&1; then
        echo "Close Android Studio completely first, or it may overwrite these settings." >&2
        exit 1
      fi
      echo "config     $dir"
      as_tmp=$(mktemp -d)
      unzip -q "$zip" -d "$as_tmp"
      (cd "$as_tmp" && find . -type f ! -name 'IntelliJ IDEA Global Settings' \
          ! -name installed.txt ! -name .DS_Store) | sed 's|^\./||' |
        while IFS= read -r f; do put "$as_tmp/$f" "$dir/$f"; done
      if [ -f "$as_tmp/installed.txt" ]; then
        echo "note: install these plugins from inside Android Studio:"
        awk '{ print "  " $0 }' "$as_tmp/installed.txt"
      fi
      rm -rf "$as_tmp" ;;
    linearmouse)
      if [ "$(uname)" = Darwin ]; then
        put "$repo/linearmouse/linearmouse.json" "$HOME/.config/linearmouse/linearmouse.json"
      else
        echo "skipped    linearmouse (macOS only)"
      fi ;;
  esac
done

# Enable the repo's plugins in a vault without disabling any it already has.
put_plugins() {
  if [ ! -s "$2" ]; then put "$1" "$2"; return; fi
  tmp=$(mktemp)
  { grep -o '"[^"]*"' "$2" || true; grep -o '"[^"]*"' "$1"; } | awk '
    !seen[$0]++ { list = list (list == "" ? "" : ",\n") "  " $0 }
    END { printf "[\n%s\n]", list }' > "$tmp"
  chmod 644 "$tmp"
  put "$tmp" "$2"
  rm -f "$tmp"
}

sha256() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1
}

# fetch URL FILE: download, printing the HTTP status.
fetch() {
  curl -sL --retry 2 --connect-timeout 10 --max-time 120 -o "$2" -w '%{http_code}' "$1" || true
}

# download KIND ID REPO VERSION SHA256: fetch a release into $cache/ID once per run.
download() {
  [ ! -d "$cache/$2" ] || return 0
  [ ! -e "$cache/$2.failed" ] || return 1
  url="https://github.com/$3/releases/download/$4"
  part="$cache/$2.part"
  case $1 in theme) main=theme.css ;; *) main=main.js ;; esac
  mkdir "$part"
  if [ "$(fetch "$url/$main" "$part/$main")" != 200 ] ||
     [ "$(fetch "$url/manifest.json" "$part/manifest.json")" != 200 ]; then
    echo "FAILED     $2 $4 (could not download from $url)" >&2
  elif [ "$(sha256 "$part/$main")" != "$5" ]; then
    echo "FAILED     $2 $4 (checksum mismatch, not installed)" >&2
  else
    status=404
    # Not every plugin has a stylesheet.
    if [ "$1" = plugin ]; then status=$(fetch "$url/styles.css" "$part/styles.css"); fi
    case $status in
      200) mv "$part" "$cache/$2"; return 0 ;;
      404) rm -f "$part/styles.css"; mv "$part" "$cache/$2"; return 0 ;;
    esac
    echo "FAILED     $2 $4 (could not download styles.css)" >&2
  fi
  : > "$cache/$2.failed"
  return 1
}

# Download the plugins and themes a vault is missing. Never touches installed ones.
install_plugins() {
  while read -r kind id source version sum; do
    case $kind in
      plugin) dest="$1/.obsidian/plugins/$id"; main=main.js ;;
      theme) dest="$1/.obsidian/themes/$id"; main=theme.css ;;
      *) continue ;;
    esac
    if [ -e "$dest/$main" ]; then continue; fi
    if [ "$dry" = 1 ]; then echo "would download $id $version"; continue; fi
    if download "$kind" "$id" "$source" "$version" "$sum"; then
      mkdir -p "$dest"
      cp "$cache/$id"/* "$dest/"
      echo "downloaded $id $version"
    fi
  done < "$repo/obsidian/downloads.txt"
}

install_vault() {
  echo "vault      $1"
  (cd "$repo/obsidian" && find . -type f -name '*.json') | sed 's|^\./||' |
    while IFS= read -r f; do
      dest="$1/.obsidian/$f"
      case $f in
        community-plugins.json) put_plugins "$repo/obsidian/$f" "$dest" ;;
        types.json)
          # Property types belong to the vault's own notes, so never replace them.
          if [ -e "$dest" ]; then echo "kept       $dest"; else put "$repo/obsidian/$f" "$dest"; fi ;;
        *) put "$repo/obsidian/$f" "$dest" ;;
      esac
    done
  if [ "$plugins" = 1 ]; then install_plugins "$1"; fi
}

cache=$(mktemp -d)
trap 'rm -rf "$cache"' EXIT

if [ -n "$vault" ]; then install_vault "$vault"; fi

if [ "$all_vaults" = 1 ]; then
  found=0
  for list in "$HOME/Library/Application Support/obsidian/obsidian.json" \
              "$config/obsidian/obsidian.json" \
              "$HOME/.var/app/md.obsidian.Obsidian/config/obsidian/obsidian.json"; do
    [ -f "$list" ] || continue
    found=1
    { grep -oE '"path" *: *"[^"]*"' "$list" || true; } |
      sed -e 's/^"path" *: *"//' -e 's/"$//' -e 's/\\\\/\\/g' |
      while IFS= read -r v; do
        if [ -d "$v/.obsidian" ]; then install_vault "$v"; else echo "skipped    $v (not found)"; fi
      done
  done
  if [ "$found" = 0 ]; then
    echo "No Obsidian vault list found. Open Obsidian once, or use --vault PATH." >&2
    exit 1
  fi
fi

if ls "$cache"/*.failed >/dev/null 2>&1; then
  echo "Some downloads failed. Run this again, or install those from inside Obsidian." >&2
  exit 1
fi
if [ "$dry" = 1 ]; then echo "Dry run: nothing was changed."; fi
