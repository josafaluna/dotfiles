#!/usr/bin/env bash
set -euo pipefail

REPO_SSH="git@github.com:josafaluna/dotfiles.git"
DOTFILES_DIR="$HOME/Projetos/Josafa/dotfiles"

info() { printf '\n==> %s\n' "$1"; }
ok()   { printf '✅ %s\n' "$1"; }
warn() { printf '⚠️  %s\n' "$1"; }

flush_tty() {
  perl -MPOSIX -e 'POSIX::tcflush(0, POSIX::TCIFLUSH)' </dev/tty 2>/dev/null || true
}

# -----------------------------------------------------------------------------
# 1. Xcode Command Line Tools
# -----------------------------------------------------------------------------
info "Verificando Xcode Command Line Tools..."
if xcode-select -p &>/dev/null; then
  ok "Xcode Command Line Tools já instalado."
else
  echo "📦 Instalando Xcode Command Line Tools..."
  xcode-select --install || true
  echo "Aguarde a janela de instalação terminar."
  until xcode-select -p &>/dev/null; do
    sleep 5
  done
  ok "Xcode Command Line Tools instalado."
fi

# -----------------------------------------------------------------------------
# 2. Estrutura de pastas de projetos
# -----------------------------------------------------------------------------
mkdir -p "$HOME/Projetos/Josafa" "$HOME/Projetos/Masterdom" "$HOME/.ssh"
chmod 700 "$HOME/.ssh"

# -----------------------------------------------------------------------------
# 3. Chaves SSH (GitHub Pessoal, GitHub Trabalho e GitLab Legado)
# -----------------------------------------------------------------------------
generate_ssh_key() {
  local key_path="$1"
  local label="$2"
  local settings_url="$3"
  local optional="${4:-false}"

  if [ -f "$key_path" ]; then
    ok "Chave SSH ($label) já existe em $key_path"
    return 0
  fi

  if [ "$optional" = "true" ]; then
    flush_tty
    printf "Deseja gerar a chave SSH para %s agora? [s/N] " "$label"
    read -r answer </dev/tty
    if [[ ! "$answer" =~ ^[sSyY]$ ]]; then
      warn "Pulando chave SSH para $label (você pode criar depois em $key_path)."
      return 0
    fi
  fi

  echo "🔑 Gerando chave SSH para $label ($key_path)..."
  flush_tty
  printf "Digite o email para a chave (%s): " "$label"
  read -r email </dev/tty

  ssh-keygen -t ed25519 -C "$email" -f "$key_path"
  eval "$(ssh-agent -s)" >/dev/null
  ssh-add --apple-use-keychain "$key_path" 2>/dev/null || ssh-add "$key_path"

  pbcopy < "${key_path}.pub"
  echo "📋 Chave pública de $label copiada para o clipboard!"
  echo "   Cole em: $settings_url"
  open "$settings_url" 2>/dev/null || true

  flush_tty
  printf "Pressione Enter após adicionar a chave no navegador..."
  read -r _ </dev/tty
}

info "Configurando chaves SSH..."
generate_ssh_key "$HOME/.ssh/id_github_personal" "GitHub Pessoal" "https://github.com/settings/ssh/new" "false"
generate_ssh_key "$HOME/.ssh/id_github_work" "GitHub Trabalho" "https://github.com/settings/ssh/new" "true"
generate_ssh_key "$HOME/.ssh/id_gitlab_work" "GitLab Legado" "https://gitlab.com/-/user_settings/ssh_keys" "true"

# Garante config SSH mínima para permitir o clone antes do Stow rodar
if [ ! -f "$HOME/.ssh/config" ]; then
  cat > "$HOME/.ssh/config" <<'EOF'
Host github.com
  HostName github.com
  User git
  AddKeysToAgent yes
  UseKeychain yes
  IdentitiesOnly yes
  IdentityFile ~/.ssh/id_github_personal
EOF
  chmod 600 "$HOME/.ssh/config"
fi

# -----------------------------------------------------------------------------
# 4. Clonar ou atualizar o repositório dotfiles
# -----------------------------------------------------------------------------
info "Clonando repositório dotfiles..."
if [ -d "$DOTFILES_DIR/.git" ]; then
  ok "Repositório já existe em $DOTFILES_DIR — atualizando..."
  git -C "$DOTFILES_DIR" pull --ff-only || warn "Não foi possível atualizar automaticamente; verifique git status."
else
  git clone "$REPO_SSH" "$DOTFILES_DIR"
  ok "Repositório clonado em $DOTFILES_DIR"
fi

# -----------------------------------------------------------------------------
# 5. Próximo passo
# -----------------------------------------------------------------------------
next_cmd="cd \"$DOTFILES_DIR\" && ./bootstrap.sh"
printf '%s' "$next_cmd" | pbcopy 2>/dev/null || true

echo ""
echo "🚀 Etapa inicial concluída!"
echo "O próximo comando foi copiado para o clipboard. Cole no terminal para continuar:"
echo ""
echo "  $next_cmd"
echo ""
