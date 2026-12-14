#!/usr/bin/env bash
# Установка набора на чистый Arch Linux (см. README.md).
#
#   ./install.sh                     — только разложить настройки и скрипты по местам
#   ./install.sh --packages          — сначала поставить пакеты из packages/base.txt
#                                      (и packages/aur.txt, если есть yay или paru)
#   ./install.sh --packages --nvidia — плюс драйвер NVIDIA (packages/nvidia.txt)
#
# Всё, что уже лежит на месте, перед заменой переименовывается в *.bak-ДАТА — ничего не теряется.
# Запускать от обычного пользователя (не через sudo): sudo спросится сам, только для pacman.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
stamp=$(date +%Y%m%d-%H%M%S)
want_pkgs=0
want_nvidia=0
for a in "$@"; do
    case $a in
        --packages) want_pkgs=1 ;;
        --nvidia)   want_nvidia=1 ;;
        -h|--help)  sed -n '2,10p' "$0"; exit 0 ;;
        *) echo "непонятный параметр: $a" >&2; exit 1 ;;
    esac
done

if [ "$(id -u)" = 0 ]; then
    echo "Запусти от своего пользователя, не от root: настройки кладутся в твою домашнюю папку." >&2
    exit 1
fi

say() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }

pkgs() { grep -v -E '^\s*(#|$)' "$1"; }

if [ $want_pkgs = 1 ]; then
    command -v pacman >/dev/null || { echo "pacman не найден — это не Arch?" >&2; exit 1; }
    list=$(pkgs "$here/packages/base.txt")
    [ $want_nvidia = 1 ] && list="$list $(pkgs "$here/packages/nvidia.txt")"
    say "Ставлю пакеты (sudo pacman)…"
    # shellcheck disable=SC2086
    sudo pacman -S --needed $list
    aur=$(command -v yay || command -v paru || true)
    if [ -n "$aur" ]; then
        say "Ставлю пакеты из AUR ($(basename "$aur"))…"
        # shellcheck disable=SC2046
        "$aur" -S --needed $(pkgs "$here/packages/aur.txt")
    else
        say "yay/paru нет — пакеты из AUR (packages/aur.txt) поставь потом сам"
    fi
    # кэш pacman: раз в неделю оставлять по 3 последние версии пакета (paccache из pacman-contrib)
    sudo systemctl enable --now paccache.timer
    # клавиатуры, которые по Bluetooth прикидываются Apple (AJAZZ K870T и т.п.): F1–F12 — сразу F-клавиши,
    # медиа — через Fn. Иначе hid_apple (fnmode=3) считает их «яблочными» и F-клавиши требуют Fn.
    echo 'options hid_apple fnmode=2' | sudo tee /etc/modprobe.d/hid_apple.conf >/dev/null
    echo 2 | sudo tee /sys/module/hid_apple/parameters/fnmode >/dev/null 2>&1 || true
fi

# положить src в dst, а то, что там уже было, сохранить рядом как .bak-ДАТА
place() {
    local src=$1 dst=$2
    if [ -e "$dst" ] || [ -L "$dst" ]; then
        mv "$dst" "$dst.bak-$stamp"
    fi
    mkdir -p "$(dirname "$dst")"
    cp -a "$src" "$dst"
}

say "Настройки → ~/.config"
for d in hypr waybar quickshell mako fuzzel kitty foot mpv btop bash networkmanager-dmenu; do
    [ -e "$here/config/$d" ] || continue
    place "$here/config/$d" "$HOME/.config/$d"
done
place "$here/config/gtk-3.0/settings.ini" "$HOME/.config/gtk-3.0/settings.ini"
place "$here/config/gtk-4.0/settings.ini" "$HOME/.config/gtk-4.0/settings.ini"

# ноутбук или ПК — по типу корпуса из DMI (8,9,10,14,31,32 — переносные)
case $(cat /sys/class/dmi/id/chassis_type 2>/dev/null) in
    8|9|10|14|31|32) laptop=1; machine=laptop-msi ;;
    *)               laptop=0; machine=desktop ;;
esac

# настройки конкретного компьютера: из старого ~/.config/hypr, если они были, иначе шаблон
# (ноутбук MSI или ПК). Hyprland 0.57+ читает hyprland.lua → machine.lua; .conf — для старых версий.
for ext in lua conf; do
    old_machine="$HOME/.config/hypr.bak-$stamp/machine.$ext"
    if [ -f "$old_machine" ]; then
        cp "$old_machine" "$HOME/.config/hypr/machine.$ext"
        say "machine.$ext взят из прежнего ~/.config/hypr"
    else
        cp "$here/config/hypr/machines/$machine.$ext" "$HOME/.config/hypr/machine.$ext"
        say "machine.$ext — шаблон $machine (мониторы и видеокарту проверь, см. README)"
    fi
done
touch "$HOME/.config/hypr/local.conf"   # личные мелочи (для hyprland.conf; у hyprland.lua — local.lua)

# пути с ноутбука (/home/alih) → своя домашняя папка
grep -rl '/home/alih' "$HOME/.config/hypr" "$HOME/.config/mpv" 2>/dev/null \
    | xargs -r sed -i "s|/home/alih|$HOME|g"

say "Скрипты → ~/.local/bin"
mkdir -p "$HOME/.local/bin"
for f in "$here"/bin/*; do
    place "$f" "$HOME/.local/bin/$(basename "$f")"
    chmod +x "$HOME/.local/bin/$(basename "$f")"
done
chmod -x "$HOME/.local/bin/hypr_popup.py" "$HOME/.local/bin/hypr_dsp.py"   # модули, их импортируют
if [ $laptop = 1 ]; then
    for f in "$here"/laptop-only/*; do
        place "$f" "$HOME/.local/bin/$(basename "$f")"
        chmod +x "$HOME/.local/bin/$(basename "$f")"
    done
    say "ноутбук: скрипты из laptop-only/ тоже в ~/.local/bin"
fi

say "Курсор Furina → ~/.icons"
place "$here/icons/Furina" "$HOME/.icons/Furina"
place "$here/icons/default" "$HOME/.icons/default"

say "Обои → ~/Pictures/wallpapers"
mkdir -p "$HOME/Pictures/wallpapers"
cp --update=none "$here"/wallpapers/* "$HOME/Pictures/wallpapers/"
[ -e "$HOME/.face" ] || cp "$here/face.png" "$HOME/.face"

# ~/.local/bin в PATH: часть сочетаний клавиш зовёт скрипты по имени
if ! grep -qs '.local/bin' "$HOME/.bash_profile"; then
    printf '\n# скрипты Hyprland (~/hypr-dotfiles)\nexport PATH="$HOME/.local/bin:$PATH"\n' >> "$HOME/.bash_profile"
    say "~/.local/bin добавлен в PATH (~/.bash_profile)"
fi

# приглашение bash с цветом и разделителями (строки с командами видны среди вывода)
if ! grep -qs 'config/bash/prompt.sh' "$HOME/.bashrc"; then
    printf '\n# приглашение (~/hypr-dotfiles)\n[ -f ~/.config/bash/prompt.sh ] && . ~/.config/bash/prompt.sh\n' >> "$HOME/.bashrc"
    say "приглашение bash подключено (~/.bashrc)"
fi

# светлая тема, значки и курсор для GTK-программ (на Wayland они читают gsettings, а не settings.ini)
if command -v gsettings >/dev/null; then
    gsettings set org.gnome.desktop.interface cursor-theme Furina 2>/dev/null || true
    gsettings set org.gnome.desktop.interface cursor-size 32 2>/dev/null || true
    gsettings set org.gnome.desktop.interface icon-theme breeze 2>/dev/null || true
    gsettings set org.gnome.desktop.interface color-scheme prefer-light 2>/dev/null || true
fi

# Firefox (Flatpak) — браузер по умолчанию; xdg-mime пишет в ~/.config/mimeapps.list,
# поэтому работает, даже если сам Firefox поставят позже
if command -v xdg-mime >/dev/null; then
    for t in x-scheme-handler/http x-scheme-handler/https x-scheme-handler/about \
             x-scheme-handler/unknown text/html application/xhtml+xml; do
        xdg-mime default org.mozilla.firefox.desktop "$t"
    done
    say "Firefox — браузер по умолчанию"
fi

cat <<'EOF'

Готово. Дальше (подробно — README.md):
  1. службы:   sudo systemctl enable --now NetworkManager bluetooth
               sudo systemctl enable sddm
  2. программы из Flathub:
               flatpak install flathub org.mozilla.firefox org.telegram.desktop
  3. обзор столов (Super+G):
               hyprpm update && hyprpm add https://github.com/hyprwm/hyprland-plugins && hyprpm enable hyprexpo
  4. перезагрузиться, в SDDM выбрать сеанс Hyprland. Шпаргалка по клавишам — Super+/
EOF
