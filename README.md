# Hyprland: перенос настроек на чистый Arch

Один набор для обоих компьютеров на Arch Linux и Hyprland 0.57+: конфиги, скрипты, курсор, обои.

- **Ноутбук** MSI Thin A15 (AMD + NVIDIA, гибридная графика).
- **Домашний ПК** (Ryzen 5 5600, RTX 5060 Ti 16 ГБ, 32 ГБ RAM).

Всё общее, кроме `machine.lua` / `machine.conf` (мониторы, видеокарта) и скриптов из `laptop-only/`.
Установщик сам понимает, где запущен (тип корпуса из DMI), и берёт нужный шаблон.

```
hypr-dotfiles/
├── install.sh            установщик: раскладывает всё по местам, по желанию ставит пакеты
├── packages/
│   ├── base.txt          пакеты из репозиториев Arch (всё, что нужно этому набору)
│   ├── nvidia.txt        драйвер NVIDIA для RTX 5060 Ti
│   ├── optional.txt      необязательное (значки Wine в трее, Steam, wireguard-tools)
│   └── aur.txt           из AUR (pwmenu); ставится, если есть yay или paru
├── config/               → ~/.config
│   ├── hypr/             hyprland.conf (общий), hyprlock, hypridle, hyprpaper
│   │   ├── machines/     desktop.lua/.conf — шаблон ПК; laptop-msi.lua/.conf — ноутбук
│   │   └── gtk/          отдельные настройки GTK для waybar (тёмные значки трея, курсор)
│   ├── quickshell/       панель (своя), см. hypr-profile
│   ├── waybar/  mako/  fuzzel/  kitty/  foot/  mpv/
│   └── gtk-3.0/  gtk-4.0/
├── bin/                  → ~/.local/bin   наши скрипты (список ниже)
├── icons/Furina          → ~/.icons       курсор Furina
├── wallpapers/           → ~/Pictures/wallpapers
├── face.png              → ~/.face        аватар (SDDM)
├── laptop-only/          → ~/.local/bin только на ноутбуке (выбор GPU, nv, hypr-check)
├── docs/wol-bot.md      план: включать ПК из Telegram с выбором Arch / Windows, см. ниже
├── tools/ani2xcur.py     конвертер курсоров Windows (.ani/.cur) → XCursor, им сделан Furina
├── tools/snapper-setup.sh  снимки системы перед обновлениями (snapper + grub-btrfs), см. ниже
├── tools/earlyoom-setup.sh  защита от зависания при нехватке памяти, см. ниже
├── tools/reckoner-local.patch  своя адаптация Reckoner-Shell (профиль reckoner), см. ниже
└── bin/hypr-profile    профили оболочки: своя панель, caelestia, silere или reckoner, см. ниже
```

## Как в Arch принято с программами

В Arch **ничего не ставится «из коробки»**. После установки есть только базовая система и то,
что ты выбрал сам. Набора «офис + плеер + браузер» нет, и это сделано нарочно: ставишь ровно то,
чем пользуешься, через `pacman -S`. Чего нет в официальных репозиториях — из AUR (через `yay` или `paru`)
или из Flathub.

Здесь так и сделано:

- `packages/base.txt` — всё, без чего не работают конфиги и скрипты: Hyprland, waybar, mako, fuzzel,
  kitty (foot — запасной терминал), PipeWire, NetworkManager, Python с GTK для наших окон, Dolphin, тема Breeze, шрифты.
- Браузер и Telegram — из **Flathub**, как на ноутбуке (`flatpak install flathub org.mozilla.firefox
  org.telegram.desktop`).
- Остальное ставь по мере надобности: `sudo pacman -S libreoffice-fresh`, `sudo pacman -S steam` и т.д.
  Посмотреть, что есть: `pacman -Ss <слово>`, вики — <https://wiki.archlinux.org>.

## Установка

### 1. Arch

Проще всего встроенным установщиком `archinstall` (есть на установочной флешке Arch):

- **Profile** → `Minimal`. Hyprland и остальное поставим своим списком. Готовый профиль Hyprland
  в archinstall тянет kitty, wofi, dunst — нам они не нужны.
- **Graphics driver** → `Nvidia (open kernel module)`. Для RTX 50xx подходит только открытый модуль.
- **Audio** → `pipewire`.
- **Network** → `NetworkManager`.
- **Additional repositories** → включить `multilib` (нужен Steam и 32-битным библиотекам NVIDIA).
- Создать своего пользователя с правами sudo.

### 2. Набор

Склонируй репозиторий (или перенеси папку флешкой / `scp`), потом от своего пользователя, **не** через sudo:

```sh
cd hypr-dotfiles
./install.sh --packages --nvidia
```

- `--packages` ставит `packages/base.txt`, `--nvidia` — ещё и `packages/nvidia.txt`.
  sudo спросится только для pacman.
- Без параметров установщик только раскладывает файлы. Это удобно, если пакеты уже стоят.
- Всё, что уже лежит на месте, установщик не затирает, а переименовывает в `*.bak-ДАТА`.

### 3. После установщика

```sh
sudo systemctl enable --now NetworkManager bluetooth
sudo systemctl enable sddm

flatpak install flathub org.mozilla.firefox org.telegram.desktop

# обзор столов (Super+G) — плагин hyprexpo
hyprpm update
hyprpm add https://github.com/hyprwm/hyprland-plugins
hyprpm enable hyprexpo
```

Перезагрузись, в SDDM выбери сеанс **Hyprland**. Шпаргалка по клавишам — **Super+/**.

## Что поправить под ПК

Всё, что зависит от компьютера, вынесено в **`~/.config/hypr/machine.conf`**. Установщик кладёт туда
шаблон `machines/desktop.conf`. Если `machine.conf` уже был, установщик оставляет прежний.

- **Мониторы.** В шаблоне стоит `monitor = , highrr, auto, 1` — любой монитор с максимальной частотой.
  Имена и режимы смотри командой `hyprctl monitors all`, потом пропиши точно, например
  `monitor = DP-1, 2560x1440@165, 0x0, 1`. Hyprland перечитывает конфиг сам.
- **NVIDIA.** Переменные уже в шаблоне. Если курсор мерцает или пропадает, раскомментируй там
  `no_hardware_cursors`.
- **Температура в waybar.** Сейчас стоит `"thermal-zone": 0`, как на ноутбуке. Для Ryzen обычно нужен датчик
  `k10temp`: найди его (`grep -l k10temp /sys/class/hwmon/*/name`) и пропиши в
  `~/.config/waybar/config.jsonc` → `"temperature"` → `"hwmon-path": "/sys/class/hwmon/hwmonN/temp1_input"`.
- **Батарея, яркость, тачпад.** На ПК их нет: модули waybar просто не покажутся,
  жесты трэкпада ни на что не влияют.
- **Wi-Fi.** Если у ПК нет Wi-Fi, список сетей в окне сети будет пустым, но **раздел VPN** в нём работает.
- **Столы.** Логика ноутбука (Acer главный, ноутбук держит стол 11) без этих мониторов отключается сама.
  Столы 1–10 живут на мониторе, где фокус.

## Сочетания клавиш (главное)

| Клавиши | Что делает |
|---|---|
| Super+Return / Super+D / Super+E / Super+B | терминал / запуск программ / Dolphin / браузер |
| **Alt+Space** | быстрый поиск: программы, открытые окна, файлы, калькулятор, Google |
| Super+V | история буфера обмена с превью картинок |
| Alt+Tab (держать) | переключение окон, как в Windows |
| Win+Tab (держать) | то же, но листаются рабочие столы (по недавности) |
| Super+1…0, Super+Shift+1…0 | перейти на стол / отправить туда окно |
| Super+N / Super+Shift+N | вставить новый стол справа / то же с окном |
| Super+G | обзор всех столов |
| Super+h j k l (+Shift / +Ctrl) | фокус / переставить окно / размер |
| Super+F, Super+Shift+V, Super+P, Super+T | на весь экран, плавающее, псевдотайлинг, направление деления |
| Super+Space | раскладка EN/RU (плашка по центру) |
| Print, Super+Shift+S, Super+Print / Shift+Print | снимок области / всего экрана: в буфер и в файл (`~/Pictures/Снимки экрана`) |
| Super+Escape / Super+Shift+Escape | меню питания / заблокировать |
| Ctrl+Shift+Esc | btop |
| **Super+/** | шпаргалка со всеми клавишами |

Панель — одна плоская полупрозрачная полоса; цвет только у состояний (активный стол — полоска снизу,
нет звука, выключен микрофон, жарко). Раскладка — рядом с часами.

Клики по панели (меню — fuzzel под значком, закрываются кликом мимо или повторным кликом):
- сеть — networkmanager-dmenu: Wi-Fi, VPN, кабель; правой кнопкой — настройки сети KDE;
- громкость — pwmenu: устройства, громкость, микрофон; правой кнопкой — без звука, колесом — ±5%;
- музыка/видео (значок появляется, только когда что-то играет: Firefox, mpv, Telegram…) — `hypr-media`:
  пауза, следующий/предыдущий, ±10 с, выбор плеера; правой кнопкой — пауза, колесом — треки;
- память — btop.

## Скрипты (`~/.local/bin`)

| Скрипт | Зачем |
|---|---|
| `hypr_popup.py`, `hypr-popup-show` | «постоянные» окна: поиск, буфер, Wi-Fi и громкость запущены заранее и живут спрятанными на скрытом столе, по вызову переезжают на экран за ~50 мс вместо ~350 |
| `hypr-search` | Alt+Space: программы, окна, файлы (индекс Baloo + папка Telegram), калькулятор |
| `hypr-cliphist-pick` | Super+V: история буфера (cliphist) с миниатюрами картинок |
| `hypr-nmdm` | клик по значку сети: networkmanager-dmenu в fuzzel (настройки — `~/.config/networkmanager-dmenu`) |
| `hypr-pwmenu` | клик по значку громкости: pwmenu в fuzzel |
| `hypr-media` | клик по значку музыки: пауза, треки, ±10 с, выбор плеера (playerctl) |
| `hypr-menu-pos` | ставит меню fuzzel на монитор под курсором, по центру под значком |
| `hypr-wifi`, `hypr-volume` | окна сети и звука для waybar (у Quickshell были свои, теперь тоже меню fuzzel) |
| `hypr-panel-popup` | старое имя для окон панели, теперь просто зовёт `hypr-popup-show` |
| `hypr-popup-dismiss` | закрывает всплывающие окна кликом мимо (повешен на каждый клик) |
| `hypr-alttab` | Alt+Tab и Win+Tab: панель с превью окон / рабочих столов, выбор мышью (постоянный процесс) |
| `hypr-alttab-ctl` | крошечный sh-клиент для биндов Alt+Tab и Win+Tab: пишет команду в FIFO демона |
| `hypr-switch`, `hypr-raise-or-run` | список всех окон; запуск из fuzzel «если открыто — перейти» |
| `hypr-ws`, `hypr-ws-insert`, `hypr-ws-compact` | столы на главном мониторе; вставка стола справа; сдвиг столов без дыр + плашка EN/RU |
| `hypr-help`, `hypr-help-toggle` | шпаргалка Super+/ |
| `hypr-power` | меню питания |
| `hypr-tray-guard` | возвращает трей waybar, если его перехватил kded6 из KDE |
| `hypr-respawn` | держит программу запущенной, пока жив этот сеанс Hyprland |
| `hypr-pip-drag`, `mpv-pip`, `mpv-pip-hypr` | «картинка в картинке» для mpv и Firefox |
| `hypr-brightness` | яркость без прав root (на ноутбуке) |
| `kitty-monitor-font` | шрифт kitty на экране ноутбука крупнее (как dpi-aware у foot), через удалённое управление kitty |
| `firefox` | обёртка: запускает Firefox из Flathub |

## Живые обои (по желанию)

На ноутбуке обои живые: **waywallen** (Flathub) рисует обои Wallpaper Engine, а на экран их выводит
`waywallen-layer-shell` из релизов `waywallen/waywallen-display`. На ПК по умолчанию стоят статичные
обои (hyprpaper, `~/.config/hypr/hyprpaper.conf`). Чтобы включить живые:

1. `flatpak install flathub org.waywallen.waywallen`.
2. Скачать `waywallen-layer-shell` (собран под Ubuntu, на Arch его лучше собрать заново) в `~/.local/bin`.
3. В `hyprland.conf` раскомментировать две строки waywallen и закомментировать `exec-once = hyprpaper`.

## Снимки системы (snapper)

Корень на btrfs, поэтому перед каждым `pacman -S`/`-Syu` можно автоматически сохранять снимок системы
«до» и «после». Настраивает всё одна команда (повторный запуск безопасен):

```
sudo bash tools/snapper-setup.sh
```

Что она делает: снимки — в отдельном подтоме `@snapshots` (→ `/.snapshots`), кэш pacman — отдельный
подтом (иначе старые пакеты застревают в снимках), хранится 10 обычных и 5 важных снимков, без почасовых.
Снимки появляются в меню GRUB, подменю «Arch Linux snapshots».

На ПК GRUB грузит UKI (`/boot/EFI/Linux/arch-linux.efi`, генератор `/etc/grub.d/15_uki`), а
grub-btrfs умеет грузить снимки только с обычными `vmlinuz` + `initramfs`. Поэтому скрипт велит
mkinitcpio собирать и `initramfs-linux.img`, а `zswap.enabled=0` из UKI переносит в
`GRUB_CMDLINE_LINUX`. Обычный пункт «Arch Linux» при этом не появляется (`10_linux` выключен нарочно) —
по умолчанию грузится UKI, как и раньше.

```
snapper list                         # список снимков (без sudo)
sudo snapper undochange 12..13       # отменить изменения между снимками 12 и 13
```

Если после обновления система не грузится: в GRUB «Arch Linux snapshots» → снимок «pre»;
загрузившись, `sudo snapper rollback` и перезагрузка. Ядро лежит в `/boot` (FAT) и в снимки не
попадает — снимок грузится с текущим ядром. Если сломалось именно ядро, выручит запасное `linux-lts`.

## Профили оболочки (своя / caelestia / silere / reckoner)

Можно держать рядом вторую оболочку — [caelestia-shell](https://github.com/caelestia-dots/shell)
(вертикальная панель, рамка вокруг экрана, лаунчер, уведомления, цвета по обоям) — и переключаться,
не ломая свою:

```
hypr-profile              # какой сейчас
hypr-profile caelestia    # переключить сразу, без выхода из сеанса
hypr-profile silere       # минимальная панель silere-shell
hypr-profile reckoner     # текстовая панель Reckoner-Shell с боковыми панелями
hypr-profile default      # вернуть своё
```

Выбор — в `~/.config/hypr/profile` (нет файла — `default`). Меняются только панель, уведомления и две
клавиши; остальное (Super+V, Alt+Пробел, Alt+Tab, живые обои, ночной режим, hypridle) общее.

| | default | caelestia | silere | reckoner |
|---|---|---|---|---|
| панель | Quickshell `~/.config/quickshell` (или waybar) | `quickshell -c caelestia` | `~/.config/silere-shell` | `~/.config/reckoner-shell` |
| уведомления | mako | свои у caelestia | свои у silere | свои у reckoner |
| Super+D | fuzzel | лаунчер caelestia | fuzzel | лаунчер reckoner |
| Super+Escape | hypr-power | меню выключения caelestia | hypr-power | hypr-power |

При первом переключении пишутся `~/.config/caelestia/shell.json` и `config.json` (если их ещё нет),
чтобы caelestia не дублировала и не ломала то, что уже есть:
- свои обои не рисует — остаются живые (waywallen);
- свой таймер бездействия выключен (у неё: блокировка через 3 мин, экран 5, сон с гибернацией 10) —
  блокирует и гасит экран hypridle + hyprlock, как в своём профиле;
- программы — Dolphin и pavucontrol (у неё по умолчанию thunar и pwvucontrol);
- caelestia-cli при смене цветовой схемы не переписывает fuzzel.ini, gtk.css, htoprc, цвета терминалов
  и т.п. — цвета меняются только в самой оболочке;
- папка обоев для её меню — `~/Pictures/wallpapers`.

Нужна caelestia-cli 2.0+. До 2.0 запрет перезаписи тем лежал в `cli.json` (`enableGtk` и т.д.), теперь
он в `config.json` (`theme.targets`), а `cli.json` для тем не читается: без `config.json` первая же смена
схемы или обоев перезапишет свои конфиги. Папка обоев тоже переехала: `paths.wallpaperDir` в `shell.json`
→ `paths.wallpapersDir` в `config.json`.

Обои в профиле caelestia остаются живыми (waywallen), а цвета caelestia берутся с них:
`hypr-wall-sync` следит за сменой обоев в waywallen и отдаёт caelestia превью текущих — картинка
на экране не меняется, пересчитываются цвета оболочки. Работает, когда схема `dynamic`:
```
caelestia scheme set -n dynamic            # цвета по обоям
caelestia scheme set -f vibrant            # вариант dynamic: vibrant / expressive / … (scheme list -f)
caelestia scheme set -n catppuccin -f mocha  # или любая готовая палитра — тогда обои не влияют
```
При смене обоев вариант и светлая/тёмная тема подбираются по ним заново. Чтобы выбранное вручную
не сбрасывалось, добавить в `config.json`: `"scheme": { "smart": { "mode": false, "flavour": false } }`.

Схема красит только саму оболочку: терминалы, fuzzel и GTK-программы не трогаются (`config.json`).

Установка — на своём quickshell, без замены на `quickshell-git` (AUR-помощник не нужен):
```
bash tools/caelestia-install.sh
```
Скрипт собирает из AUR caelestia-shell, caelestia-cli и их AUR-зависимости, а в PKGBUILD оболочки
меняет зависимость `quickshell-git` на `quickshell`.

### silere

[silere-shell](https://github.com/s3rven/silere-shell) — тонкая панель с одним меню (клик по активному
столу), уведомлениями и OSD громкости. Нужны Quickshell 0.3.2+ и Qt 6.10+. Поставить:
```
git clone --branch v1.13.0 --depth 1 https://github.com/s3rven/silere-shell ~/.config/silere-shell
```
Её `install.sh` не запускать: он дописывает в hyprland.lua свой автозапуск, а панель тут запускает `hypr-bar`.

При первом переключении пишется `~/.config/silere-shell/settings.json` (если его ещё нет):
- ночной свет — провайдер `wlsunset`, которого тут нет: иначе переключатель в её меню убивал бы
  `hyprsunset`, которым управляет `hypr-nightlight`;
- плашки EN/RU и «какой стол» скрыты (они оформлены под mako), раскладка показана в панели.

Уведомление, пришедшее, пока панель перезапускается, будит mako через D-Bus, и он забирает их себе —
поэтому `hypr-bar` перед запуском silere его завершает. Папки silere нет — запустится своя панель.

### reckoner

[Reckoner-Shell](https://github.com/Narla7/Reckoner-Shell) — тонкая текстовая панель, боковые панели справа,
свои уведомления и лаунчер. Ставится с локальной адаптацией `tools/reckoner-local.patch` (сделана поверх
коммита `0174dd5`), из папки этого набора:
```
git clone https://github.com/Narla7/Reckoner-Shell ~/.config/reckoner-shell
git -C ~/.config/reckoner-shell checkout -b local 0174dd55fa183fd7335e81fa9c700ffc46246e36
git -C ~/.config/reckoner-shell apply "$PWD/tools/reckoner-local.patch"
```
Её `install.sh` не запускать: панель тут запускает `hypr-bar`, а hyprland.lua свой.

Что меняет патч:
- панель на каждом мониторе, боковые панели — на том, где фокус;
- столы этого монитора вместо жёстких 1–5, столы 11–20 подписаны 1–10;
- трей и раскладка в панели, часы 24 ч;
- свои обои не рисуются, пока их не выбрали: видны живые (waywallen);
- плашки EN/RU и «какой стол» не показываются карточками.

Папки reckoner нет — запустится своя панель.

## Нехватка памяти (earlyoom)

```
sudo bash tools/earlyoom-setup.sh
```

Когда кончаются и ОЗУ, и zram, earlyoom убивает один самый прожорливый процесс (в первую очередь вкладки
браузера и electron), а не ждёт OOM-киллер ядра, до которого система успевает намертво зависнуть.
Hyprland, панель и звук он не трогает. Что убито: `journalctl -u earlyoom`.

systemd-oomd здесь не подходит: Hyprland запущен без uwsm, все программы в одной cgroup сессии,
а oomd убивает cgroup целиком — то есть вместе с Hyprland.

## Включение ПК из Telegram (план)

Бот на роутере с OpenWrt будит домашний ПК по сети и выбирает, что загрузить: `/arch` или `/windows`.
Пока это только инструкция, `install.sh` ничего из неё не ставит: [docs/wol-bot.md](docs/wol-bot.md).

## Грабли, на которые уже наступили (чтобы не наступать снова)

- **Dolphin «Открыть с помощью» пустой.** KDE строит меню по `XDG_MENU_PREFIX`. В Arch для этого нужен
  пакет `archlinux-xdg-menu` и `XDG_MENU_PREFIX=arch-` (уже в `machine.conf`). Переменная должна попасть
  и в окружение D-Bus: этим занимается первая строка `exec-once` с `dbus-update-activation-environment`.
  Иначе служба kded6 пересоберёт кэш пустым. Починить сразу: `kbuildsycoca6 --noincremental`.
- **Пустой трей.** Программы KDE будят kded6, а тот отбирает трей у waybar. Это лечит `hypr-tray-guard`.
- **Курсор Adwaita над кнопками waybar.** GTK на Wayland берёт курсор из gsettings, а не из `settings.ini`.
  Поэтому waybar запускается с `GSETTINGS_BACKEND=keyfile` и своими настройками в `~/.config/hypr/gtk`.
- **Всплывающие окна.** Окна поиска, буфера, Wi-Fi и громкости живут на столе `special:hypr-popups`.
  Правило `pin = yes` с ними несовместимо. Своим скриптам, которые ищут «открытые» окна,
  нужен фильтр `workspace.id > 0`.
- **Фоновые программы** запускать только через `hypr-respawn`, не голым циклом. Иначе после выхода
  из Hyprland они продолжат крутиться.
- **Треск и заикание звука под нагрузкой** (запись в OBS, сборка, игры). PipeWire получает realtime-приоритет
  только через `rtkit`. Если его нет, в `journalctl --user -u pipewire` будет `RTKit error: ServiceUnknown`,
  и звук работает как обычная программа. Пакет `rtkit` есть в `packages/base.txt`. Поставить на месте:
  `sudo pacman -S rtkit && systemctl --user restart pipewire wireplumber`. Проверка:
  `ps -L -o cls,rtprio,comm -p $(pgrep -x pipewire)` — у `data-loop.0` должно быть `RR 20`.
- **Обзор столов.** Плагин hyprexpo в Arch грузит `hyprpm` уже после чтения конфига. Поэтому Super+G вызывает
  его через `hyprctl dispatch`, а жест `hyprexpo-gesture` закомментирован (на ПК нет тачпада).

## Как менять набор

Правки делать здесь, в репозитории, и раскладывать `./install.sh` (или копировать изменённый файл
в `~/.config` / `~/.local/bin`). Если поправил что-то прямо в `~/.config` на одной машине — скопируй файл
обратно сюда и закоммить, тогда на второй машине хватит `git pull && ./install.sh`.
`machine.lua` / `machine.conf` установщик не трогает, если они уже были.
