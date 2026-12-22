# Shared zsh setup. Load it at the end of ~/.zshrc:
#   source "$HOME/.config/zsh/dotfiles.zsh"
# Keep anything private or specific to one computer in ~/.zshrc itself.

alias cls='clear'

_ytdlp() {
    if ! command -v yt-dlp &> /dev/null; then
        if command -v brew &> /dev/null; then
            echo "yt-dlp is not installed. Installing via Homebrew..."
            brew install yt-dlp || return 1
        else
            echo "yt-dlp is not installed. See https://github.com/yt-dlp/yt-dlp/wiki/Installation"
            return 1
        fi
    fi
    yt-dlp "$@"
}

# Download best MP4 (H.264 video + AAC audio, most compatible)
ytdlpmp4() {
    _ytdlp -f "bestvideo[vcodec^=avc1]+bestaudio[acodec^=mp4a]/best[vcodec^=avc1]/bestvideo+bestaudio/best" --merge-output-format mp4 "$@"
}

# Download best MP3 (audio-only, highest quality)
ytdlpmp3() {
    _ytdlp -f "bestaudio/best" --extract-audio --audio-format mp3 --audio-quality 0 "$@"
}

# Load a plugin from wherever Homebrew or a Linux package manager put it.
_load_zsh_plugin() {
    local dir
    for dir in /opt/homebrew/share /usr/local/share /home/linuxbrew/.linuxbrew/share \
               /usr/share/zsh/plugins /usr/share; do
        if [[ -r "$dir/$1/$1.zsh" ]]; then
            source "$dir/$1/$1.zsh"
            return
        fi
    done
    echo "zsh: $1 not found. Install it with 'brew install $1' (or your package manager)." >&2
}

# Skip plugins ~/.zshrc has already loaded. Syntax highlighting must come last.
(( $+functions[_zsh_autosuggest_start] )) || _load_zsh_plugin zsh-autosuggestions
(( $+functions[_zsh_highlight] )) || _load_zsh_plugin zsh-syntax-highlighting
unfunction _load_zsh_plugin
