#!/usr/bin/env bash
# earlyoom: при нехватке памяти убивает один прожорливый процесс раньше, чем система зависнет.
# Не systemd-oomd: Hyprland запущен без uwsm, все программы в одной cgroup сессии, и oomd
# либо не видит их, либо убил бы сессию целиком.
#
# Запуск: sudo bash pc/tools/earlyoom-setup.sh   (повторный запуск безопасен)
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "запусти через sudo" >&2; exit 1; }

pacman -S --needed --noconfirm earlyoom

# systemd подставляет $EARLYOOM_ARGS, разбивая по пробелам, кавычки НЕ разбирает:
# поэтому регулярки без кавычек и без пробелов (пробел в «Web Content» — точкой).
#  -m 5 -s 10  срабатывать, когда свободно <5% ОЗУ И <10% swap (пока жив zram — не трогает)
#  -r 0        без ежечасного отчёта в журнал
#  --avoid     композитор, панель, звук, вход
#  --prefer    вкладки браузера, electron, тяжёлые инструменты разработки
cat > /etc/default/earlyoom <<'CONF'
# сгенерировано pc/tools/earlyoom-setup.sh
EARLYOOM_ARGS="-m 5 -s 10 -r 0 --avoid ^(Hyprland|quickshell|Xwayland|pipewire|pipewire-pulse|wireplumber|systemd|systemd-.*|sddm|dbus-.*)$ --prefer ^(Web.Content|Isolated.Web.Co|chrome|chromium|electron|java|clangd|node)$"
CONF

systemctl enable earlyoom
systemctl restart earlyoom
sleep 1
journalctl -u earlyoom -b --no-pager -n 15
