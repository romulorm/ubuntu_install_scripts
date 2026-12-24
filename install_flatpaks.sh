#!/usr/bin/env bash

# Script para instalar os aplicativos flatpak do arquivo install_flatpaks.txt no Ubuntu ou seus derivados.
# Script to install the Flatpak applications listed in install_flatpaks.txt on Ubuntu or its derivatives.
# # Execute with: ./install_zsh_omz.sh

set -euo pipefail

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Execute este script como usuário normal, sem sudo." >&2
  exit 1
fi

if ! command -v flatpak >/dev/null 2>&1; then
  echo "O Flatpak não está instalado. Instale-o e execute este script novamente." >&2
  exit 1
fi

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
app_list="$script_dir/install_flatpaks.txt"

if [[ ! -r "$app_list" ]]; then
  echo "Não foi possível ler a lista de aplicativos: $app_list" >&2
  exit 1
fi

if ! flatpak remotes --user --columns=name | grep -Fxq flathub; then
  echo "Adicionando o repositório Flathub para este usuário..."
  flatpak remote-add --user --if-not-exists flathub \
    https://flathub.org/repo/flathub.flatpakrepo
fi

installed=0
skipped=0
failed=()
processed=0

while IFS= read -r app_id || [[ -n "$app_id" ]]; do
  app_id="${app_id#"${app_id%%[![:space:]]*}"}"
  app_id="${app_id%"${app_id##*[![:space:]]}"}"

  [[ -z "$app_id" || "$app_id" == \#* ]] && continue
  processed=$((processed + 1))

  if flatpak info "$app_id" >/dev/null 2>&1; then
    echo "Já instalado: $app_id"
    skipped=$((skipped + 1))
  elif flatpak install --user --assumeyes flathub "$app_id"; then
    installed=$((installed + 1))
  else
    echo "Falha ao instalar: $app_id" >&2
    failed+=("$app_id")
  fi
done < "$app_list"

if [[ "$processed" -eq 0 ]]; then
  echo "A lista não contém nenhum aplicativo para instalar: $app_list" >&2
  exit 1
fi

echo
echo "Concluído: $installed instalado(s), $skipped já instalado(s), ${#failed[@]} com falha."

if [[ "${#failed[@]}" -gt 0 ]]; then
  printf 'Falhas: %s\n' "${failed[*]}" >&2
  exit 1
fi
