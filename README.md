# Dotfiles — Josafá Luna

Repositório enxuto para configurar rapidamente meu ambiente de desenvolvimento Fullstack + IA no macOS (troca de Mac ou formatação), usando **Homebrew (`Brewfile`)**, **GNU Stow** e **Bash** idempotente.

## Instalação em um Mac zerado

Execute no Terminal:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/josafaluna/dotfiles/main/init.sh)"
```

O `init.sh` prepara o Xcode Command Line Tools, gera suas chaves SSH (GitHub pessoal, GitHub trabalho e GitLab legado), cria a estrutura `~/Projetos/` e clona este repositório em `~/Projetos/Josafa/dotfiles`.

Em seguida, execute o bootstrap:

```bash
cd ~/Projetos/Josafa/dotfiles && ./bootstrap.sh
```

## Uso modular do `bootstrap.sh`

O script é **idempotente** (pode ser re-executado sempre que você adicionar pacotes ou editar configs) e aceita flags individuais:

```bash
./bootstrap.sh              # Setup completo
./bootstrap.sh --brew       # Atualiza/instala pacotes e apps do Brewfile
./bootstrap.sh --shell      # Oh My Zsh + plugins + Node LTS (fnm) + git-lfs
./bootstrap.sh --stow       # Cria symlinks (com backup automático em ~/.dotfiles-backup)
./bootstrap.sh --git        # Configura ~/.gitconfig-personal, ~/.gitconfig-work e ~/.secrets
./bootstrap.sh --macos      # Aplica preferências do sistema (~/.macos)
./bootstrap.sh --checklist  # Mostra checklist de downloads manuais e logins
```

## Estrutura do repositório

```text
.
├── init.sh          # Bootstrap de dia zero (Xcode CLT + chaves SSH + clone)
├── bootstrap.sh     # Instalador principal idempotente e modular
├── Brewfile         # CLIs, runtimes, fontes, casks e Mac App Store (mas)
├── .stowrc          # --target="$HOME" e --no-folding
├── zsh/             # .zshrc e .zprofile (Oh My Zsh + fnm + pnpm + bun + aliases)
├── starship/        # .config/starship.toml (tema Dracula)
├── git/             # .gitconfig (com includeIf), .gitignore_global e templates .example
├── ssh/             # .ssh/config (OrbStack + GitHub pessoal/trabalho + GitLab)
├── karabiner/       # .config/karabiner/karabiner.json (regra Logitech K380)
└── macos/           # .macos (preferências do Finder, Dock, teclado, trackpad e screenshots)
```

## Git pessoal vs. trabalho (sem expor emails no repo)

O arquivo [git/.gitconfig](git/.gitconfig) não contém emails hardcoded. Ele carrega arquivos locais criados pelo `./bootstrap.sh --git`:

| Pasta | Arquivo local | Chave SSH usada |
| --- | --- | --- |
| `~/Projetos/Josafa/` (e padrão) | `~/.gitconfig-personal` | `~/.ssh/id_github_personal` (`github.com`) |
| `~/Projetos/Masterdom/` (GitHub) | `~/.gitconfig-work` | `~/.ssh/id_github_work` (`github-work` via `insteadOf` automático) |
| `~/Projetos/Masterdom/` (GitLab legado) | `~/.gitconfig-work` | `~/.ssh/id_gitlab_work` (`gitlab.com`) |

Segredos de ambiente ficam em `~/.secrets` (fora do Git), carregado automaticamente pelo `.zshrc`.

## Apps manuais (fora do Homebrew)

- **LinkMyMac:** https://linkmymac.com
- **Kaspersky Password Manager:** https://www.kaspersky.com/password-manager
- **Folder Preview:** instalado via `mas` no `Brewfile` (requer login na Mac App Store)
