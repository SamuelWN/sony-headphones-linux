#!/usr/bin/env bash
set -euo pipefail

plasmoid_id="io.github.vyomjain6904.sony-headphones"
install_target="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids/$plasmoid_id"

if ! command -v kpackagetool6 >/dev/null 2>&1; then
  printf 'kpackagetool6 is required to uninstall the KDE Plasma 6 widget.\n' >&2
  exit 1
fi

if [ ! -d "$install_target" ]; then
  printf 'Plasmoid %s is not installed in %s.\n' "$plasmoid_id" "$install_target"
  exit 0
fi

kpackagetool6 --type Plasma/Applet --remove "$plasmoid_id"
printf 'Removed KDE Plasma 6 Plasmoid %s from user space.\n' "$plasmoid_id"
