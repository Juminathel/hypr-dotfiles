#!/usr/bin/env bash
# Ставит caelestia-shell + caelestia-cli из AUR, но на ТВОЁМ quickshell (пакет quickshell из extra),
# без замены на quickshell-git: в PKGBUILD зависимость quickshell-git меняется на quickshell.
# Почему можно: caelestia 2.5.0 вышла 2026-09-18, quickshell 0.3.2 — позже; её C++-плагин
# с quickshell не линкуется, только с Qt.
#
# AUR-помощник не нужен: AUR-пакеты собираются makepkg по очереди (сначала зависимости).
# Запуск от себя, НЕ через sudo:  bash tools/caelestia-install.sh
# Потом:  hypr-profile caelestia     (вернуть своё: hypr-profile default)
set -euo pipefail
[ "$(id -u)" != 0 ] || { echo "запускай без sudo (makepkg сам спросит пароль)" >&2; exit 1; }
say() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }

work=$(mktemp -d /tmp/caelestia-build.XXXX)
trap 'rm -rf "$work"' EXIT

aur() {   # aur <пакет> [sed-выражение для PKGBUILD]
    local p=$1
    if pacman -Q "$p" >/dev/null 2>&1; then say "$p уже стоит"; return; fi
    say "AUR: $p"
    git clone -q "https://aur.archlinux.org/$p.git" "$work/$p"
    [ -n "${2:-}" ] && sed -i "$2" "$work/$p/PKGBUILD"
    echo 'options+=(!debug)' >> "$work/$p/PKGBUILD"   # без лишних пакетов *-debug
    (cd "$work/$p" && makepkg -sir --noconfirm --needed --asdeps)
}

pacman -Q quickshell >/dev/null 2>&1 || { echo "нет пакета quickshell (sudo pacman -S quickshell)" >&2; exit 1; }
sudo pacman -S --needed --noconfirm base-devel git

# зависимости из AUR (остальные makepkg -s поставит из репозиториев сам)
aur python-materialyoucolor
aur qt6-m3shapes-git
aur libcava
aur ttf-rubik-vf
# с caelestia-cli 2.0: общая библиотека и TUI, обе только в AUR
aur ftxui
aur caelestia-lib
aur caelestia-cli
aur caelestia-shell "s/'quickshell-git'/'quickshell'/"
# сами оболочка и cli — не «зависимости»: чтобы pacman -Qdt не предлагал их удалить
sudo pacman -D --asexplicit caelestia-shell caelestia-cli >/dev/null

say "Готово. quickshell остался свой: $(pacman -Q quickshell)"
say "Включить:  hypr-profile caelestia      вернуть:  hypr-profile default"
