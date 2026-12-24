#!/usr/bin/env bash

# Script para instalar os aplicativos .deb do Google Chrome, Visual Studio Code e Docker engine no Ubuntu ou seus derivados.
# Script to install the Google Chrome, Visual Studio Code, and Docker Engine .deb packages on Ubuntu or its derivatives.
# Execute with: ./install_deb_packages.sh

set -euo pipefail

# Instala Chrome, VS Code e Docker a partir dos repositórios oficiais.

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Execute este script como usuário normal, sem sudo." >&2
  exit 1
fi

if ! command -v apt-get >/dev/null 2>&1 || ! command -v sudo >/dev/null 2>&1; then
  echo "Este script requer apt-get e sudo." >&2
  exit 1
fi

if [[ ! -r /etc/os-release ]]; then
  echo "Não foi possível identificar a distribuição." >&2
  exit 1
fi

# shellcheck disable=SC1091
source /etc/os-release

ask_install() {
  local app_name="$1"
  local answer

  while true; do
    if ! read -r -p "Deseja instalar $app_name? [s/N] " answer; then
      echo
      return 1
    fi

    case "${answer,,}" in
      s|sim|y|yes) return 0 ;;
      ""|n|nao|não|no) return 1 ;;
      *) echo "Responda s (sim) ou n (não)." ;;
    esac
  done
}

install_chrome=0
install_vscode=0
install_docker=0

ask_install "Google Chrome" && install_chrome=1 || true
ask_install "Visual Studio Code" && install_vscode=1 || true
ask_install "Docker Engine" && install_docker=1 || true

if (( install_chrome + install_vscode + install_docker == 0 )); then
  echo "Nenhum pacote foi selecionado."
  exit 0
fi

architecture="$(dpkg --print-architecture)"
if (( install_chrome )) && [[ "$architecture" != "amd64" ]]; then
  echo "O repositório oficial do Google Chrome para Linux requer arquitetura amd64." >&2
  exit 1
fi

docker_repo_distro=""
docker_repo_codename=""
if (( install_docker )); then
  if [[ "${ID:-}" == "ubuntu" || " ${ID_LIKE:-} " == *" ubuntu "* ]]; then
    docker_repo_distro="ubuntu"
    docker_repo_codename="${UBUNTU_CODENAME:-${VERSION_CODENAME:-}}"
  elif [[ "${ID:-}" == "debian" || " ${ID_LIKE:-} " == *" debian "* ]]; then
    docker_repo_distro="debian"
    docker_repo_codename="${VERSION_CODENAME:-}"
  else
    echo "O repositório oficial do Docker requer Ubuntu, Debian ou uma derivada compatível." >&2
    exit 1
  fi

  if [[ -z "$docker_repo_codename" ]]; then
    echo "Não foi possível determinar o codinome da distribuição para o repositório do Docker." >&2
    exit 1
  fi
fi

sudo -v
sudo apt-get update
sudo apt-get install -y ca-certificates curl gnupg
sudo install -d -m 0755 /etc/apt/keyrings

add_apt_key() {
  local url="$1"
  local keyring="$2"

  curl -fsSL "$url" | gpg --dearmor | sudo tee "$keyring" >/dev/null
  sudo chmod 0644 "$keyring"
}

if (( install_chrome )); then
  add_apt_key \
    "https://dl.google.com/linux/linux_signing_key.pub" \
    "/etc/apt/keyrings/google-chrome.gpg"
  printf '%s\n' \
    "deb [arch=amd64 signed-by=/etc/apt/keyrings/google-chrome.gpg] https://dl.google.com/linux/chrome/deb/ stable main" \
    | sudo tee /etc/apt/sources.list.d/google-chrome.list >/dev/null
fi

if (( install_vscode )); then
  add_apt_key \
    "https://packages.microsoft.com/keys/microsoft.asc" \
    "/etc/apt/keyrings/microsoft.gpg"
  printf '%s\n' \
    "deb [arch=$architecture signed-by=/etc/apt/keyrings/microsoft.gpg] https://packages.microsoft.com/repos/code stable main" \
    | sudo tee /etc/apt/sources.list.d/vscode.list >/dev/null
fi

if (( install_docker )); then
  add_apt_key \
    "https://download.docker.com/linux/$docker_repo_distro/gpg" \
    "/etc/apt/keyrings/docker.gpg"
  printf '%s\n' \
    "deb [arch=$architecture signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/$docker_repo_distro $docker_repo_codename stable" \
    | sudo tee /etc/apt/sources.list.d/docker.list >/dev/null
fi

sudo apt-get update

packages=()
(( install_chrome )) && packages+=(google-chrome-stable)
(( install_vscode )) && packages+=(code)
if (( install_docker )); then
  packages+=(docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin)
fi

sudo apt-get install -y "${packages[@]}"

if (( install_docker )); then
  current_user="$(id -un)"
  sudo usermod -aG docker "$current_user"
  echo
  echo "O usuário $current_user foi adicionado ao grupo docker."
  echo "Encerre a sessão e entre novamente para que a alteração tenha efeito."
  echo "A associação ao grupo docker concede privilégios equivalentes aos de root."
fi

echo "Instalação concluída."
