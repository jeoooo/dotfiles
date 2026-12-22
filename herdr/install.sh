#!/usr/bin/env sh
# Linux/macOS installer: copies config.toml and leaves default_shell unset,
# so herdr uses $SHELL (fish on CachyOS by default).
set -e
dir="${XDG_CONFIG_HOME:-$HOME/.config}/herdr"
mkdir -p "$dir"
cp "$(dirname "$0")/config.toml" "$dir/config.toml"
echo "Installed to $dir/config.toml (shell: \$SHELL = ${SHELL:-unset})"
herdr config check
herdr server reload-config 2>/dev/null || true
