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
picked=

usage() {
  cat <<'USAGE'
Usage: ./install.sh [--dry-run] [--vault PATH | --all-vaults] [name ...]

Names: ghostty nvim oh-my-posh herdr ccstatusline linearmouse
With no names, installs all of them (linearmouse on macOS only).

  --dry-run      show what would change without changing anything
  --vault PATH   install the Obsidian settings into this vault
                 (on its own, installs only those)
  --all-vaults   the same, for every vault Obsidian knows about
USAGE
}

while [ $# -gt 0 ]; do
  case $1 in
    --dry-run) dry=1 ;;
    --vault)
      [ $# -ge 2 ] || { echo "--vault needs a path" >&2; exit 2; }
      vault=$2; shift ;;
    --all-vaults) all_vaults=1 ;;
    -h|--help) usage; exit 0 ;;
    ghostty|nvim|oh-my-posh|herdr|ccstatusline|linearmouse) picked="$picked $1" ;;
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

if [ -z "$picked" ] && [ -z "$vault" ] && [ "$all_vaults" = 0 ]; then
  picked="ghostty nvim oh-my-posh herdr ccstatusline"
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
    nvim) put "$repo/nvim" "$config/nvim" ;;
    oh-my-posh)
      put "$repo/oh-my-posh/config.json" "$HOME/.config/oh-my-posh/config.json"
      if ! grep -qs 'oh-my-posh init' "$HOME/.zshrc" "$HOME/.bashrc"; then
        echo "note: add this to ~/.zshrc (for bash, use 'init bash' in ~/.bashrc):"
        echo '  eval "$(oh-my-posh init zsh --config "$HOME/.config/oh-my-posh/config.json")"'
      fi ;;
    herdr) put "$repo/herdr/config.toml" "$config/herdr/config.toml" ;;
    ccstatusline)
      put "$repo/ccstatusline/settings.json" "$HOME/.config/ccstatusline/settings.json" ;;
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
}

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

if [ "$dry" = 1 ]; then echo "Dry run: nothing was changed."; fi
