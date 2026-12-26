# -----------------------------------------------------------------------------
# 1. Ambiente Base (Homebrew & Helpers)
# Deve vir primeiro para garantir PATH e fpath antes do Oh My Zsh
# -----------------------------------------------------------------------------
if [ -x "/opt/homebrew/bin/brew" ]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [ -x "/usr/local/bin/brew" ]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi

path_prepend() {
  case ":$PATH:" in
    *":$1:"*) ;;
    *) export PATH="$1:$PATH" ;;
  esac
}

has() {
  command -v "$1" >/dev/null 2>&1
}

# -----------------------------------------------------------------------------
# 2. Completions (fpath antes do compinit do Oh My Zsh)
# -----------------------------------------------------------------------------
if [ -d "$HOME/.docker/completions" ]; then
  fpath=("$HOME/.docker/completions" $fpath)
fi

if [ -n "${HOMEBREW_PREFIX:-}" ] && [ -d "$HOMEBREW_PREFIX/share/zsh-completions" ]; then
  fpath=("$HOMEBREW_PREFIX/share/zsh-completions" $fpath)
fi

# -----------------------------------------------------------------------------
# 3. Oh My Zsh
# -----------------------------------------------------------------------------
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="" # Desativado em favor do Starship

# Nota: zsh-history-substring-search deve vir DEPOIS de zsh-syntax-highlighting
plugins=(
  git
  docker
  zsh-autosuggestions
  zsh-syntax-highlighting
  zsh-history-substring-search
)

[ -s "$ZSH/oh-my-zsh.sh" ] && source "$ZSH/oh-my-zsh.sh"

# Histórico (depois do Oh My Zsh, que define os próprios valores)
HISTSIZE=100000
SAVEHIST=100000
setopt HIST_IGNORE_ALL_DUPS HIST_REDUCE_BLANKS

# Setas ↑/↓ buscam no histórico pelo texto já digitado
if (( $+widgets[history-substring-search-up] )); then
  bindkey '^[[A' history-substring-search-up
  bindkey '^[[B' history-substring-search-down
  bindkey '^[OA' history-substring-search-up
  bindkey '^[OB' history-substring-search-down
fi

# -----------------------------------------------------------------------------
# 4. Locale, Editor e Segredos
# -----------------------------------------------------------------------------
export LANG="en_US.UTF-8"
export LC_ALL="en_US.UTF-8"
export EDITOR="code --wait"
export VISUAL="code --wait"

[ -f "$HOME/.secrets" ] && source "$HOME/.secrets"

# -----------------------------------------------------------------------------
# 5. PATH & Ferramentas de Desenvolvimento
# -----------------------------------------------------------------------------
path_prepend "$HOME/.local/bin"

# pnpm
export PNPM_HOME="$HOME/Library/pnpm"
path_prepend "$PNPM_HOME"

# bun
export BUN_INSTALL="$HOME/.bun"
path_prepend "$BUN_INSTALL/bin"
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"

# fnm (Node.js)
has fnm && eval "$(fnm env --use-on-cd --shell zsh)"

# fzf
if has fzf; then
  source <(fzf --zsh) 2>/dev/null || { [ -f "$HOME/.fzf.zsh" ] && source "$HOME/.fzf.zsh"; }
fi

# zoxide (navegação inteligente com `z`)
has zoxide && eval "$(zoxide init zsh)"

# bat (tema Dracula alinhado com o Starship)
if has bat; then
  export BAT_THEME="Dracula"
  alias bathelp='bat --plain --language=help'
  help() {
    "$@" --help 2>&1 | bathelp
  }
fi

# -----------------------------------------------------------------------------
# 6. Docker / BuildKit
# -----------------------------------------------------------------------------
export BUILDKIT_COLORS="run=189,147,249:cancel=241,250,140:error=255,85,85:warning=241,250,140"

# -----------------------------------------------------------------------------
# 7. Aliases
# -----------------------------------------------------------------------------
alias reload='source ~/.zshrc'
alias zshconf='code ~/.zshrc'
alias secrets='code ~/.secrets'
alias codexconf='code ~/.codex/config.toml'

alias ..='cd ..'
alias ...='cd ../..'
alias c='clear'
alias vv='code .'
alias proj='cd "$HOME/Projetos"'
alias projj='cd "$HOME/Projetos/Josafa"'
alias projm='cd "$HOME/Projetos/Masterdom"'

# Listagem (eza com fallback para ls padrão)
if has eza; then
  alias ls='eza --icons --group-directories-first'
  alias ll='eza --icons --group-directories-first -la'
  alias la='eza --icons --group-directories-first -a'
  alias lt='eza --icons --group-directories-first --tree --level=2'
else
  alias ll='ls -lah'
  alias la='ls -A'
fi

# Python / Node
alias python="python3"
alias pip="pip3"
alias py='python'
alias pv='python -V'
alias pipv='pip -V'
alias nv='node -v'

# Git (o plugin 'git' do OMZ já cobre ga, gaa, gc, gcm, gp, gl, gco, gb, gsw, gd)
alias gs='git status -sb'

# Package Managers
alias ni='npm install'
alias nr='npm run'
alias ns='npm start'
alias nt='npm test'
alias pi='pnpm install'
alias pr='pnpm run'
alias pt='pnpm test'
alias bi='bun install'
alias br='bun run'

# Docker
alias dps='docker ps'
alias dimg='docker images'
alias dlog='docker logs -f'
alias dex='docker exec -it'
alias dcomp='docker compose'
alias dcup='docker compose up'
alias dcupd='docker compose up -d'
alias dcdown='docker compose down'
alias dcb='docker compose build'

# AI CLIs
alias ai-codex='codex'
alias ai-claude='claude'
alias codexls='codex mcp list'
alias codexdoctor='codex doctor'
alias claudemcps='claude mcp list'

# -----------------------------------------------------------------------------
# 8. Funções Utilitárias
# -----------------------------------------------------------------------------
cleannode() {
  if [[ "$PWD" == "$HOME" || "$PWD" == "/" ]]; then
    echo "⚠️  Por segurança, evite rodar cleannode diretamente na pasta HOME ou raiz."
    return 1
  fi

  echo "🔍 Buscando pastas node_modules em $(pwd)..."
  local dirs=()
  while IFS= read -r dir; do
    dirs+=("$dir")
  done < <(find . -name "node_modules" -type d -prune 2>/dev/null)

  if [[ ${#dirs[@]} -eq 0 ]]; then
    echo "✅ Nenhuma pasta node_modules encontrada por aqui."
    return 0
  fi

  echo "Encontradas ${#dirs[@]} pasta(s):"
  printf '  - %s\n' "${dirs[@]}"
  read -q "REPLY?Deseja remover todas elas? [s/N] "
  echo ""
  [[ "$REPLY" != [sSyY] ]] && echo "❌ Operação cancelada." && return 0

  local total_kb=0
  for dir in "${dirs[@]}"; do
    local size_kb
    size_kb=$(du -sk "$dir" 2>/dev/null | awk '{print $1}')
    if [[ -n "$size_kb" ]]; then
      total_kb=$((total_kb + size_kb))
      local item_mb
      item_mb=$(awk "BEGIN {printf \"%.1f\", $size_kb/1024}")
      echo "🗑️  Removendo [${item_mb} MB]: $dir"
      rm -rf "$dir"
    fi
  done

  echo "--------------------------------------"
  if [[ $total_kb -ge 1048576 ]]; then
    local total_gb
    total_gb=$(awk "BEGIN {printf \"%.2f\", $total_kb/1048576}")
    echo "✨ Concluído! ${#dirs[@]} pasta(s) removida(s) | Liberado: ${total_gb} GB"
  else
    local total_mb
    total_mb=$(awk "BEGIN {printf \"%.2f\", $total_kb/1024}")
    echo "✨ Concluído! ${#dirs[@]} pasta(s) removida(s) | Liberado: ${total_mb} MB"
  fi
}

cleancache() {
  echo "🧹 Iniciando limpeza dos caches globais..."
  echo "--------------------------------------"

  has npm && echo "📦 Esvaziando cache do NPM..." && npm cache clean --force
  has yarn && echo "🧶 Esvaziando cache do Yarn..." && yarn cache clean
  has pnpm && echo "🟡 Otimizando a store do PNPM..." && pnpm store prune

  echo "--------------------------------------"
  echo "✨ Todos os caches de pacotes foram zerados!"
}

# -----------------------------------------------------------------------------
# 9. Prompt (Starship deve ser sempre o último)
# -----------------------------------------------------------------------------
has starship && eval "$(starship init zsh)"

# Mantém ~/.local/bin em primeiro no PATH, sem entradas repetidas
typeset -U path
path=("$HOME/.local/bin" $path)
