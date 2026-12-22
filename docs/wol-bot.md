# Включение ПК из Telegram с выбором Arch или Windows

> **Состояние: план, ещё не установлено.** Скрипты прогнаны в контейнере OpenWrt с заглушками вместо
> Telegram и сетевой карты. На настоящем роутере и ПК их ещё не запускали.

Бот живёт на домашнем роутере с OpenWrt. Пишешь ему команду — выключенный ПК включается и загружает
нужную систему.

| Команда | Что происходит |
|---|---|
| `/arch` | ПК включается, грузится Arch |
| `/windows` | ПК включается, Arch стартует, видит выбор и перезагружается в Windows |
| `/status` | отвечает ли ПК в сети и ждёт ли выбор Windows |

## Как это работает

Пакет Wake-on-LAN (WoL) только включает компьютер, передать в нём «загрузи Windows» нельзя. Поэтому выбор
хранит роутер, а Arch спрашивает его при каждой загрузке.

```
/windows ──► роутер: запомнить «windows» на 5 минут, послать WoL
                                  │
                                  ▼
             ПК включился ──► GRUB ──► Arch
                                        │  pcboot-check: «что грузить?»
                                        ▼
                       роутер отвечает один раз: windows или arch
                             │                        │
                          windows                   arch / нет ответа
                             ▼                        ▼
             efibootmgr --bootnext, перезагрузка    остаёмся в Arch
                             ▼
                          Windows
```

- Выбор одноразовый: роутер забывает его, как только отдал, или через 5 минут. Зациклиться нельзя.
- `BootNext` действует на одну загрузку. После Windows ПК по умолчанию снова грузит GRUB и Arch.
- Включили кнопкой или роутер молчит — остаётся Arch. Windows в меню GRUB работает как раньше.
- Бот сам опрашивает Telegram, поэтому белый IP и открытые порты не нужны.

### Почему через Arch

| Вариант | За | Против |
|---|---|---|
| **Через Arch (выбран)** | надёжно, GRUB не меняем | Windows стартует примерно на полминуты дольше |
| GRUB сам спрашивает роутер по сети | сразу нужная система | зависит от поддержки сети в UEFI, часто капризничает |

### Чего схема не умеет

- **Будить в другую систему из сна.** Спящий ПК вернётся туда, где уснул. Команды рассчитаны на выключенный.
- **Переключать уже работающий ПК.** Если Arch запущен, `/windows` сработает, только когда его перезагрузят
  в ближайшие 5 минут. Из Windows бот в Arch не переведёт.
- **Проходить пароль диска.** Если Arch на ПК зашифрован и спрашивает пароль до загрузки, до проверки дело
  не дойдёт.

## Что понадобится

- ПК подключён к роутеру **кабелем**.
- На роутере OpenWrt есть веб-интерфейс LuCI (нужен его веб-сервер `uhttpd`) и SSH.
- Данные ниже. **Репозиторий публичный: настоящие значения сюда не вписывать**, только в файлы на роутере и ПК.

| Что | Где взять | В примерах |
|---|---|---|
| Токен бота | @BotFather → `/newbot` | `123456:ABC...` |
| Свой Telegram ID | шаг 2.2 | `111111111` |
| MAC сетевой карты ПК | на ПК: `ip -br link`, проводная карта (`en...`) | `aa:bb:cc:dd:ee:ff` |
| IP роутера | на ПК: `ip route`, адрес после `default via` | `192.168.1.1` |
| IP для ПК | любой свободный в домашней сети | `192.168.1.50` |

## Шаг 1. Научить ПК просыпаться

Начинать отсюда: если WoL не заработает, остальное не имеет смысла.

### 1.1. BIOS

- Включить пробуждение по сети: `Wake on LAN`, `Resume by PCI-E Device`, `Power On By PCI-E` — название
  зависит от платы.
- Выключить `ErP` / `EuP`: он обесточивает сетевую карту у выключенного ПК.
- Первым в порядке загрузки должен стоять GRUB (обычно `UEFI OS`, `arch` или `GRUB`), не `Windows Boot Manager`.

### 1.2. Arch

```sh
sudo pacman -S --needed ethtool efibootmgr curl
nmcli -f NAME,TYPE,DEVICE connection show --active      # имя проводного подключения и карты

sudo nmcli connection modify "ИМЯ_ПОДКЛЮЧЕНИЯ" 802-3-ethernet.wake-on-lan magic
sudo nmcli connection up "ИМЯ_ПОДКЛЮЧЕНИЯ"

sudo ethtool КАРТА | grep Wake-on
```

В `Supports Wake-on` должна быть буква `g`, а строка `Wake-on` должна стать `g` (`d` — выключено).

Ещё нужно, чтобы UEFI знал про Windows, а GRUB по умолчанию грузил Arch:

```sh
efibootmgr | grep "Windows Boot Manager"     # должна быть строка вида Boot0002* Windows Boot Manager
grep GRUB_DEFAULT /etc/default/grub          # 0, и первым в меню GRUB стоит Arch
```

### 1.3. Windows

Нужно, чтобы ПК просыпался и после выключения из Windows:

1. Отключить быстрый запуск: Панель управления → Электропитание → «Действия кнопок питания» →
   снять «Включить быстрый запуск». С ним Windows не выключается полностью, и карта может не проснуться.
2. Диспетчер устройств → сетевая карта → «Управление электропитанием»: разрешить выводить компьютер из
   ждущего режима, только через «магический пакет».
3. Там же, вкладка «Дополнительно»: включить `Wake on Magic Packet` и `Shutdown Wake-On-Lan`, если они есть.

## Шаг 2. Роутер

Всё в этом шаге — по SSH на роутере: `ssh root@192.168.1.1`.

### 2.1. Пакеты и постоянный IP для ПК

```sh
opkg update && opkg install curl ca-bundle etherwake
# в новых версиях OpenWrt вместо opkg — apk:
# apk update && apk add curl ca-bundle etherwake

uci add dhcp host
uci set dhcp.@host[-1].name='pc'
uci set dhcp.@host[-1].mac='aa:bb:cc:dd:ee:ff'
uci set dhcp.@host[-1].ip='192.168.1.50'
uci commit dhcp
service dnsmasq restart
```

После этого переподключить сеть на ПК, чтобы он получил новый адрес.

**Проверка WoL.** Выключить ПК и выполнить на роутере `etherwake -i br-lan -b aa:bb:cc:dd:ee:ff`. ПК должен
включиться. Проверить дважды: после выключения из Arch и после выключения из Windows. Не включается —
вернуться к шагу 1.

### 2.2. Настройки бота

Написать своему новому боту любое сообщение и узнать свой ID (подставить токен):

```sh
curl -s "https://api.telegram.org/bot123456:ABC.../getUpdates" | jsonfilter -e '@.result[*].message.from.id'
```

Файл `/etc/pcboot.conf`:

```sh
TOKEN='123456:ABC...'
ADMIN_ID='111111111'
PC_MAC='aa:bb:cc:dd:ee:ff'
PC_IP='192.168.1.50'
LAN_IF='br-lan'
```

```sh
chmod 600 /etc/pcboot.conf      # внутри токен
```

### 2.3. Бот: `/usr/bin/pcboot-bot`

```sh
#!/bin/sh
# Telegram-бот: включает ПК по WoL и запоминает, какую систему грузить.
. /etc/pcboot.conf

CHOICE=/tmp/pcboot.choice    # внутри — время (по uptime), до которого действует выбор Windows
TTL=300                      # сколько секунд ждать, пока ПК спросит
MAX_AGE=120                  # команды старше не выполнять: роутер мог долго быть без сети

uptime_s() { read -r up _ </proc/uptime; echo "${up%%.*}"; }

# api МЕТОД ключ=значение...   Адрес с токеном идёт через stdin, чтобы его не было видно в ps.
api() {
    method=$1; shift
    for kv; do set -- "$@" --data-urlencode "$kv"; shift; done
    printf 'url = "https://api.telegram.org/bot%s/%s"\n' "$TOKEN" "$method" |
        curl -fsS -m 70 -K - "$@"
}

say() { api sendMessage "chat_id=$ADMIN_ID" "text=$1" >/dev/null; }

wake() { etherwake -i "$LAN_IF" -b "$PC_MAC"; }

# Windows обычно не отвечает на ping, поэтому смотрим ещё и ARP. 10 секунд нужны, чтобы ядро
# успело выкинуть старую запись о выключенном ПК.
online() {
    ping -c 1 -W 1 "$PC_IP" >/dev/null 2>&1 && return 0
    ping -c 10 -W 1 "$PC_IP" >/dev/null 2>&1 && return 0
    awk -v ip="$PC_IP" '$1 == ip && $3 == "0x2" { f = 1 } END { exit !f }' /proc/net/arp
}

pending() { [ -f "$CHOICE" ] && [ "$(uptime_s)" -le "$(cat "$CHOICE")" ]; }

handle() {
    case $1 in
    /arch)
        rm -f "$CHOICE"
        if wake; then say "Включаю ПК, загрузится Arch."
        else say "Не получилось послать WoL, смотри logread на роутере."; fi ;;
    /windows)
        echo $(( $(uptime_s) + TTL )) >"$CHOICE"
        if wake; then say "Включаю ПК. Сначала стартует Arch, потом он перезагрузится в Windows."
        else rm -f "$CHOICE"; say "Не получилось послать WoL, смотри logread на роутере."; fi ;;
    /status)
        if online; then s="ПК отвечает в сети."; else s="ПК не отвечает."; fi
        if pending; then s="$s Выбрана Windows, жду, когда ПК спросит."; fi
        say "$s" ;;
    *)
        say "Команды: /arch, /windows, /status" ;;
    esac
}

offset=0
while :; do
    resp=$(api getUpdates "offset=$offset" limit=1 timeout=50 'allowed_updates=["message"]') ||
        { sleep 10; continue; }
    get() { printf '%s' "$resp" | jsonfilter -e "@.result[0].$1" 2>/dev/null; }

    id=$(get update_id)
    [ -n "$id" ] || { sleep 1; continue; }
    offset=$((id + 1))

    # только личный чат с хозяином, остальных молча пропускаем
    [ "$(get message.from.id)" = "$ADMIN_ID" ] || continue
    [ "$(get message.chat.id)" = "$ADMIN_ID" ] || continue
    [ $(( $(date +%s) - $(get message.date) )) -le "$MAX_AGE" ] || continue

    handle "$(get message.text)"
done
```

### 2.4. Ответ для ПК: `/www/cgi-bin/pcboot`

```sh
#!/bin/sh
# Говорит ПК, какую систему грузить: windows (один раз) или arch.
. /etc/pcboot.conf
CHOICE=/tmp/pcboot.choice

printf 'Content-Type: text/plain\r\n\r\n'
[ "$REMOTE_ADDR" = "$PC_IP" ] || { echo arch; exit 0; }

answer=arch
if [ -f "$CHOICE" ]; then
    read -r until <"$CHOICE"
    read -r up _ </proc/uptime
    [ "${up%%.*}" -le "$until" ] && answer=windows
    rm -f "$CHOICE"
fi
echo "$answer"
```

### 2.5. Автозапуск: `/etc/init.d/pcboot-bot`

```sh
#!/bin/sh /etc/rc.common
USE_PROCD=1
START=95

start_service() {
    procd_open_instance
    procd_set_param command /usr/bin/pcboot-bot
    procd_set_param respawn
    procd_set_param stdout 1
    procd_set_param stderr 1
    procd_close_instance
}
```

Включить и сохранить файлы при обновлении прошивки:

```sh
chmod +x /usr/bin/pcboot-bot /www/cgi-bin/pcboot /etc/init.d/pcboot-bot
/etc/init.d/pcboot-bot enable
/etc/init.d/pcboot-bot start

cat >>/etc/sysupgrade.conf <<'EOF'
/etc/pcboot.conf
/usr/bin/pcboot-bot
/www/cgi-bin/pcboot
/etc/init.d/pcboot-bot
EOF
```

После обновления прошивки пакеты из 2.1 надо поставить заново и ещё раз выполнить
`/etc/init.d/pcboot-bot enable`.

Чтобы команды появились в меню бота: @BotFather → `/setcommands` → выбрать бота и отправить

```
arch - включить ПК в Arch
windows - включить ПК в Windows
status - включён ли ПК
```

## Шаг 3. Arch спрашивает роутер

### 3.1. `/usr/local/bin/pcboot-check`

В `ROUTER` подставить адрес своего роутера.

```sh
#!/bin/sh
# При загрузке спрашивает роутер, не нужна ли Windows. Любая ошибка = остаёмся в Arch.
ROUTER=192.168.1.1

choice=$(curl -fsS -m 3 --retry 3 --retry-connrefused "http://$ROUTER/cgi-bin/pcboot") || exit 0
[ "$choice" = windows ] || exit 0

num=$(efibootmgr | sed -n 's/^Boot\([0-9A-Fa-f]\{4\}\)\*\{0,1\} Windows Boot Manager.*/\1/p' | head -n 1)
[ -n "$num" ] || { echo "в UEFI нет записи Windows Boot Manager" >&2; exit 1; }

efibootmgr --bootnext "$num" >/dev/null && systemctl reboot
```

### 3.2. `/etc/systemd/system/pcboot-check.service`

```ini
[Unit]
Description=Спросить роутер, не нужна ли Windows
Wants=network-online.target
After=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/pcboot-check

[Install]
WantedBy=multi-user.target
```

```sh
sudo chmod +x /usr/local/bin/pcboot-check
sudo systemctl daemon-reload
sudo systemctl enable pcboot-check
systemctl is-enabled NetworkManager-wait-online     # должно быть enabled
```

Вход в систему служба не задерживает. При `/windows` экран SDDM может мелькнуть перед перезагрузкой.

## Шаг 4. Проверка

1. На ПК в Arch: `curl http://192.168.1.1/cgi-bin/pcboot` → `arch`.
2. Отправить `/windows` при запущенном Arch и повторить `curl` дважды: сначала `windows`, потом `arch`.
   Саму службу при этом не запускать — она перезагрузит ПК.
3. Проверить переход отдельно от бота: `sudo efibootmgr --bootnext НОМЕР_WINDOWS && systemctl reboot` →
   грузится Windows, а следующая перезагрузка снова ведёт в Arch.
4. Выключить ПК → `/arch` → загрузился Arch.
5. Выключить ПК → `/windows` → загрузилась Windows.
6. Выключить ПК **из Windows** → `/arch` → загрузился Arch.
7. Написать боту с чужого аккаунта → бот молчит.

## Если не работает

| Что видно | Куда смотреть |
|---|---|
| Бот молчит | На роутере: `logread -e pcboot`. `404` или `401` — неверный токен, `409` — бот запущен где-то ещё. Проверить `ADMIN_ID` и время на роутере (`date`) |
| Бот отвечает, ПК не включается | Лампочка на сетевом порту выключенного ПК должна гореть. Не горит — `ErP` в BIOS. Горит — `ethtool` в Arch, быстрый запуск в Windows |
| Просыпается после Arch, но не после Windows | Шаг 1.3 |
| `/windows`, а остаётся Arch | На ПК: `journalctl -b -u pcboot-check`. Затем `curl` из шага 4: если всегда `arch`, у ПК не тот IP, что в `PC_IP` |
| `curl` получает `301`, `307` или ошибку | В LuCI включён переход на HTTPS: `uci set uhttpd.main.redirect_https='0'; uci commit uhttpd; service uhttpd restart` |
| `/arch`, а грузится Windows | Windows поставила себя первой в UEFI: вернуть GRUB на первое место в BIOS или через `efibootmgr --bootorder` |

## Безопасность

- Бот слушает только `ADMIN_ID` и только в личном чате.
- Токен лежит в `/etc/pcboot.conf` с правами `600`. Если утёк: @BotFather → `/revoke`.
- Страница `/cgi-bin/pcboot` отдаёт выбор только IP самого ПК. Из интернета её закрывает обычный файрвол
  OpenWrt, если порт 80 не открывали специально.

## Как убрать

```sh
# роутер
/etc/init.d/pcboot-bot stop; /etc/init.d/pcboot-bot disable
rm -f /etc/pcboot.conf /usr/bin/pcboot-bot /www/cgi-bin/pcboot /etc/init.d/pcboot-bot /tmp/pcboot.choice
sed -i '/pcboot/d' /etc/sysupgrade.conf

# ПК
sudo systemctl disable pcboot-check
sudo rm /usr/local/bin/pcboot-check /etc/systemd/system/pcboot-check.service
```
