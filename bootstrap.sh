#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STOW_PACKAGES=(zsh starship git ssh karabiner macos)
HOMEBREW_READY=false

info() { printf '\n==> %s\n' "$1"; }
ok()   { printf '✅ %s\n' "$1"; }
warn() { printf '⚠️  %s\n' "$1"; }

flush_stdin() {
  if [ -t 0 ]; then
    perl -MPOSIX -e 'POSIX::tcflush(0, POSIX::TCIFLUSH)' 2>/dev/null || true
  fi
}

usage() {
  cat <<'EOF'
Uso: ./bootstrap.sh [opções]

Sem opções, executa o setup completo de forma idempotente.

Opções:
  --brew        Instala Homebrew (se necessário) e pacotes do Brewfile
  --shell       Instala Oh My Zsh, plugins customizados, fnm LTS e git-lfs
  --stow        Faz backup de arquivos existentes e cria symlinks com Stow
  --git         Cria ~/.gitconfig-personal, ~/.gitconfig-work e ~/.secrets
  --macos       Aplica preferências do sistema (~/.macos)
  --checklist   Exibe o checklist pós-instalação (apps manuais e logins)
  -h, --help    Mostra esta ajuda
EOF
}

# -----------------------------------------------------------------------------
# 1. Homebrew + Brewfile
# -----------------------------------------------------------------------------
setup_homebrew() {
  if [ "$HOMEBREW_READY" = "true" ]; then
    return 0
  fi

  if command -v brew &>/dev/null; then
    ok "Homebrew já instalado em $(brew --prefix)"
  elif [ -x "/opt/homebrew/bin/brew" ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
    ok "Homebrew carregado de /opt/homebrew"
  elif [ -x "/usr/local/bin/brew" ]; then
    eval "$(/usr/local/bin/brew shellenv)"
    ok "Homebrew carregado de /usr/local"
  else
    info "Instalando Homebrew..."
    NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    if [ -x "/opt/homebrew/bin/brew" ]; then
      eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [ -x "/usr/local/bin/brew" ]; then
      eval "$(/usr/local/bin/brew shellenv)"
    fi
    ok "Homebrew instalado."
  fi

  HOMEBREW_READY=true
}

install_brewfile() {
  info "Instalando pacotes e apps do Brewfile..."
  setup_homebrew
  if brew bundle --file="$DOTFILES_DIR/Brewfile"; then
    ok "Todos os pacotes do Brewfile foram instalados/verificados."
  else
    warn "Alguns itens do Brewfile falharam (comum para apps da App Store via 'mas' sem login prévio)."
    warn "Faça login na Mac App Store e rode './bootstrap.sh --brew' novamente se precisar."
  fi
}

# -----------------------------------------------------------------------------
# 2. Shell (Oh My Zsh + plugins + Node LTS via fnm + git-lfs)
# -----------------------------------------------------------------------------
install_omz_plugin() {
  local name="$1"
  local repo="$2"
  local target="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins/$name"

  if [ -d "$target/.git" ]; then
    git -C "$target" pull --ff-only >/dev/null 2>&1 || true
    ok "Plugin OMZ '$name' já instalado."
  else
    git clone --depth=1 "$repo" "$target"
    ok "Plugin OMZ '$name' instalado."
  fi
}

setup_shell() {
  info "Configurando Zsh, Oh My Zsh, plugins e runtimes..."
  setup_homebrew

  if [ -d "$HOME/.oh-my-zsh" ]; then
    ok "Oh My Zsh já instalado."
  else
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended --keep-zshrc
    ok "Oh My Zsh instalado."
  fi

  install_omz_plugin "zsh-autosuggestions" "https://github.com/zsh-users/zsh-autosuggestions.git"
  install_omz_plugin "zsh-syntax-highlighting" "https://github.com/zsh-users/zsh-syntax-highlighting.git"
  install_omz_plugin "zsh-history-substring-search" "https://github.com/zsh-users/zsh-history-substring-search.git"

  # Evita o aviso "insecure directories" do compinit (exigido pelo zsh-completions)
  local brew_share
  brew_share="$(brew --prefix)/share"
  [ -d "$brew_share" ] && chmod go-w "$brew_share"

  if command -v fnm &>/dev/null; then
    eval "$(fnm env --shell bash)"
    fnm install --lts
    fnm default lts-latest
    ok "Node.js LTS configurado via fnm ($(node -v 2>/dev/null || echo 'pronto'))."
  else
    warn "fnm não encontrado. Rode './bootstrap.sh --brew' primeiro."
  fi

  if command -v git-lfs &>/dev/null; then
    git lfs install >/dev/null
    ok "Git LFS configurado."
  fi
}

# -----------------------------------------------------------------------------
# 3. Symlinks com GNU Stow (com backup seguro de arquivos não-symlink)
# -----------------------------------------------------------------------------
backup_if_real_file() {
  local target="$1"
  local backup_dir="$2"

  if [ -e "$target" ] && [ ! -L "$target" ]; then
    local rel_path="${target#"$HOME/"}"
    mkdir -p "$backup_dir/$(dirname "$rel_path")"
    mv "$target" "$backup_dir/$rel_path"
    warn "Backup criado: $target -> $backup_dir/$rel_path"
  fi
}

setup_stow() {
  info "Criando symlinks com GNU Stow..."
  setup_homebrew

  if ! command -v stow &>/dev/null; then
    brew install stow
  fi

  # Remove .DS_Store que abortam o stow
  find "$DOTFILES_DIR" -name .DS_Store -not -path '*/.git/*' -delete

  # Garante diretórios base reais (para --no-folding não linkar pastas inteiras)
  mkdir -p "$HOME/.config/karabiner" "$HOME/.ssh"
  chmod 700 "$HOME/.ssh"

  local backup_dir="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
  local managed_targets=(
    "$HOME/.zshrc"
    "$HOME/.zprofile"
    "$HOME/.config/starship.toml"
    "$HOME/.gitconfig"
    "$HOME/.gitignore_global"
    "$HOME/.ssh/config"
    "$HOME/.config/karabiner/karabiner.json"
    "$HOME/.macos"
  )

  for target in "${managed_targets[@]}"; do
    backup_if_real_file "$target" "$backup_dir"
  done

  (
    cd "$DOTFILES_DIR"
    for pkg in "${STOW_PACKAGES[@]}"; do
      stow -R "$pkg"
      ok "Stow aplicado: $pkg"
    done
  )

  chmod 700 "$HOME/.ssh"
  [ -f "$HOME/.ssh/config" ] && chmod 600 "$HOME/.ssh/config"
  [ -f "$HOME/.macos" ] && chmod +x "$HOME/.macos"
}

# -----------------------------------------------------------------------------
# 4. Identidades locais do Git (emails fora do repositório) e ~/.secrets
# -----------------------------------------------------------------------------
setup_git_identities() {
  info "Verificando pastas de projetos, identidades Git locais e ~/.secrets..."
  mkdir -p "$HOME/Projetos/Josafa" "$HOME/Projetos/Masterdom"

  if [ ! -f "$HOME/.secrets" ]; then
    touch "$HOME/.secrets"
    chmod 600 "$HOME/.secrets"
    ok "Arquivo ~/.secrets criado (chmod 600)."
  else
    ok "Arquivo ~/.secrets já existe."
  fi

  if [ -f "$HOME/.gitconfig-personal" ]; then
    ok "Identidade pessoal já existe em ~/.gitconfig-personal."
  else
    echo "📝 Criando ~/.gitconfig-personal (fora do Git):"
    flush_stdin
    printf "Nome completo [Josafá Luna]: "
    read -r personal_name
    personal_name="${personal_name:-Josafá Luna}"
    printf "Email pessoal (GitHub pessoal): "
    read -r personal_email

    if [ -n "$personal_email" ]; then
      cat > "$HOME/.gitconfig-personal" <<EOF
[user]
	name = $personal_name
	email = $personal_email
EOF
      ok "Criado ~/.gitconfig-personal."
    else
      warn "Email vazio — pulando ~/.gitconfig-personal (copie depois de git/.gitconfig-personal.example)."
    fi
  fi

  if [ -f "$HOME/.gitconfig-work" ]; then
    ok "Identidade de trabalho já existe em ~/.gitconfig-work."
  else
    flush_stdin
    printf "Deseja configurar ~/.gitconfig-work (~/Projetos/Masterdom) agora? [S/n] "
    read -r setup_work
    if [[ ! "$setup_work" =~ ^[nN]$ ]]; then
      printf "Nome completo [Josafá Luna]: "
      read -r work_name
      work_name="${work_name:-Josafá Luna}"
      printf "Email de trabalho: "
      read -r work_email

      if [ -n "$work_email" ]; then
        cat > "$HOME/.gitconfig-work" <<EOF
[user]
	name = $work_name
	email = $work_email

[url "git@github-work:"]
	insteadOf = git@github.com:
EOF
        ok "Criado ~/.gitconfig-work (com redirecionamento automático para SSH github-work)."
      else
        warn "Email vazio — pulando ~/.gitconfig-work (copie depois de git/.gitconfig-work.example)."
      fi
    fi
  fi
}

# -----------------------------------------------------------------------------
# 5. Preferências do macOS
# -----------------------------------------------------------------------------
apply_macos() {
  local force="${1:-false}"
  if [ ! -f "$HOME/.macos" ]; then
    warn "~/.macos não encontrado. Rode './bootstrap.sh --stow' primeiro."
    return 0
  fi

  if [ "$force" = "true" ]; then
    info "Aplicando preferências do macOS..."
    chmod +x "$HOME/.macos"
    "$HOME/.macos"
    return 0
  fi

  flush_stdin
  printf "\nDeseja aplicar as preferências do macOS (~/.macos) agora? [s/N] "
  read -r answer
  if [[ "$answer" =~ ^[sSyY]$ ]]; then
    chmod +x "$HOME/.macos"
    "$HOME/.macos"
  else
    warn "Preferências do macOS puladas (rode './bootstrap.sh --macos' quando quiser)."
  fi
}

# -----------------------------------------------------------------------------
# 6. Checklist Pós-Instalação
# -----------------------------------------------------------------------------
print_checklist() {
  cat <<'EOF'

===============================================================================
📋 CHECKLIST PÓS-INSTALAÇÃO
===============================================================================

1. Downloads manuais (sem cask oficial no Homebrew):
   - LinkMyMac: https://linkmymac.com
   - Kaspersky Password Manager: https://www.kaspersky.com/password-manager

2. Mac App Store (se 'mas' ainda não instalou):
   - Faça login na App Store e instale "Folder Preview" (ou rode ./bootstrap.sh --brew)

3. Permissões e ajustes iniciais no macOS:
   - Terminal.app: definir fonte "JetBrainsMono Nerd Font" (para os ícones do Starship)
   - Raycast: desativar atalho do Spotlight (⌘+Space) e ativar no Raycast
   - Karabiner-Elements: conceder permissões (config do K380 já está linkada!)
   - Shottr: ativar 'Launch at login' e pasta ~/Pictures/Screenshots
   - AlDente / Stats / Vorssaint / LaunchOS / EasyDMG: ativar 'Launch at login' e permissões
   - Logi Options+ / InstantView: conceder permissões de acessibilidade e gravação de tela

4. Logins e CLIs:
   - Autenticar CLIs: `gh auth login` e `glab auth login`
   - Logins em apps: Google Chrome, Google Drive, VS Code (Settings Sync),
     Antigravity, Claude Code (`claude`), Codex (`codex`), Granola,
     Fantastical, Obsidian, ZenNotes, Bruno, OrbStack, Orca
   - Recarregar shell: `exec zsh`

===============================================================================
EOF
}

# -----------------------------------------------------------------------------
# Execução principal
# -----------------------------------------------------------------------------
RUN_BREW=false
RUN_SHELL=false
RUN_STOW=false
RUN_GIT=false
RUN_MACOS=false
FORCE_MACOS=false
RUN_CHECKLIST=false

if [ $# -eq 0 ]; then
  RUN_BREW=true
  RUN_SHELL=true
  RUN_STOW=true
  RUN_GIT=true
  RUN_MACOS=true
  RUN_CHECKLIST=true
else
  for arg in "$@"; do
    case "$arg" in
      --brew)      RUN_BREW=true ;;
      --shell)     RUN_SHELL=true ;;
      --stow)      RUN_STOW=true ;;
      --git)       RUN_GIT=true ;;
      --macos)     RUN_MACOS=true; FORCE_MACOS=true ;;
      --checklist) RUN_CHECKLIST=true ;;
      -h|--help)   usage; exit 0 ;;
      *)
        echo "❌ Opção desconhecida: $arg" >&2
        usage >&2
        exit 1
        ;;
    esac
  done
fi

$RUN_BREW      && install_brewfile
$RUN_SHELL     && setup_shell
$RUN_STOW      && setup_stow
$RUN_GIT       && setup_git_identities
$RUN_MACOS     && apply_macos "$FORCE_MACOS"
$RUN_CHECKLIST && print_checklist

ok "Bootstrap finalizado!"
