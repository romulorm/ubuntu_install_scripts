#!/usr/bin/env bash

# Script para instalar no Ubuntu ou seus derivados o shell zsh, o ohmyzsh, configurar o tema agnoster, instalar os plugins git, ubuntu, auto-suggestions
# Script to install the zsh shell and Oh My Zsh on Ubuntu or its derivatives, configure the agnoster theme, and install the git, ubuntu, and zsh-autosuggestions plugins.
# Execute with: ./install_flatpaks.sh

set -euo pipefail

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Execute este script como usuário normal, sem sudo; ele usa sudo apenas quando necessário." >&2
  exit 1
fi

if [[ ! -r /etc/os-release ]]; then
  echo "Não foi possível identificar a distribuição." >&2
  exit 1
fi

# shellcheck disable=SC1091
source /etc/os-release
if [[ "${ID:-}" != "ubuntu" && " ${ID_LIKE:-} " != *" ubuntu "* ]]; then
  echo "Este script foi feito para Ubuntu e distribuições derivadas." >&2
  exit 1
fi

if ! command -v sudo >/dev/null 2>&1; then
  echo "O comando sudo é necessário para instalar os pacotes." >&2
  exit 1
fi

sudo -v
sudo apt-get update
sudo apt-get install -y zsh git fonts-powerline

zsh_bin="$(command -v zsh)"
omz_dir="$HOME/.oh-my-zsh"
custom_dir="$omz_dir/custom"
autosuggestions_dir="$custom_dir/plugins/zsh-autosuggestions"
zshrc="$HOME/.zshrc"

if [[ ! -d "$omz_dir" ]]; then
  git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$omz_dir"
elif [[ ! -f "$omz_dir/oh-my-zsh.sh" ]]; then
  echo "$omz_dir existe, mas não parece ser uma instalação válida do Oh My Zsh." >&2
  exit 1
fi

if [[ ! -d "$omz_dir/plugins/git" || ! -d "$omz_dir/plugins/ubuntu" ]]; then
  echo "Os plugins git/ubuntu não foram encontrados na instalação do Oh My Zsh." >&2
  exit 1
fi

mkdir -p "$custom_dir/plugins"
if [[ ! -d "$autosuggestions_dir" ]]; then
  git clone --depth=1 https://github.com/zsh-users/zsh-autosuggestions.git \
    "$autosuggestions_dir"
fi

if [[ -e "$zshrc" ]]; then
  backup="$zshrc.backup.$(date +%Y%m%d%H%M%S)"
  while [[ -e "$backup" ]]; do
    backup="${backup}.1"
  done
  cp -p "$zshrc" "$backup"
  echo "Configuração anterior salva em: $backup"
fi

tmp_zshrc="$(mktemp "$HOME/.zshrc.XXXXXX")"
trap 'rm -f "$tmp_zshrc"' EXIT
cat >"$tmp_zshrc" <<'ZSHRC'
export ZSH="$HOME/.oh-my-zsh"

ZSH_THEME="agnoster"

plugins=(
  git
  ubuntu
  zsh-autosuggestions
)

source "$ZSH/oh-my-zsh.sh"

# General aliases
alias zshconfig="vim ~/.zshrc"
alias zshreload="source ~/.zshrc"
alias fup="flatpak update"
alias ls="ls -la"
alias cls="clear"

ZSHRC
chmod 644 "$tmp_zshrc"
mv "$tmp_zshrc" "$zshrc"
trap - EXIT

username="$(id -un)"
current_shell="$(getent passwd "$username" | cut -d: -f7)"
if [[ "$current_shell" != "$zsh_bin" ]]; then
  if grep -Fxq "$zsh_bin" /etc/shells; then
    sudo chsh -s "$zsh_bin" "$username"
    echo "Shell padrão alterado para $zsh_bin."
  else
    echo "$zsh_bin não está listado em /etc/shells; não foi possível alterá-lo como shell padrão." >&2
  fi
fi

echo "Instalação concluída. Abra um novo terminal ou execute: zsh"
