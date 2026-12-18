#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
project_dir="$(cd -- "$script_dir/.." && pwd)"
plasmoid_id="io.github.vyomjain6904.sony-headphones"
plasmoid_src="$project_dir/plasma/$plasmoid_id"
install_root="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids"
install_target="$install_root/$plasmoid_id"

if ! command -v kpackagetool6 >/dev/null 2>&1; then
  printf 'kpackagetool6 is required to install the KDE Plasma 6 widget.\n' >&2
  exit 1
fi

if [ ! -f "$plasmoid_src/metadata.json" ]; then
  printf 'Plasmoid source directory is missing: %s\n' "$plasmoid_src" >&2
  exit 1
fi

if ! cmp -s "$project_dir/Model.js" "$plasmoid_src/contents/code/Model.js"; then
  printf 'Plasmoid Model.js is out of sync with root Model.js; sync before installing.\n' >&2
  exit 1
fi

if [ -d "$install_target" ]; then
  kpackagetool6 --type Plasma/Applet --upgrade "$plasmoid_src"
else
  kpackagetool6 --type Plasma/Applet --install "$plasmoid_src"
fi

printf '%s\n' \
  "Installed KDE Plasma 6 Plasmoid to: $install_target" \
  'Add "Sony Headphones" to a panel or enable it in System Tray settings.' \
  "Preview standalone with: plasmawindowed $plasmoid_id"
