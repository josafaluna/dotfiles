# Homebrew
if [ -x "/opt/homebrew/bin/brew" ]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [ -x "/usr/local/bin/brew" ]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi

# Ferramentas locais (Antigravity CLI, Codex, uv, Claude Code, etc.)
export PATH="$HOME/.local/bin:$HOME/.docker/bin:$PATH"

# OrbStack CLI integration
[ -r "$HOME/.orbstack/shell/init.zsh" ] && source "$HOME/.orbstack/shell/init.zsh" 2>/dev/null || :
