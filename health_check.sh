#!/bin/bash
# ЛР6. Проверка состояния Linux-сервера. Вариант 12.

REPORT="health_$(hostname)_$(date +%Y%m%d_%H%M%S).txt"

CPU_LIMIT=75
RAM_LIMIT=90
DISK_LIMIT=80
SERVICES=(ssh apache2)

{
    echo "=== Отчёт о состоянии сервера ==="
    echo "Сервер:   $(hostname)"
    echo "Дата:     $(date '+%Y-%m-%d %H:%M:%S %Z')"
    echo "Аптайм:   $(uptime -p)"
    echo "ОС:       $(grep '^PRETTY_NAME=' /etc/os-release | cut -d'"' -f2)"
    echo "Ядро:     $(uname -r)"
    echo

    echo "--- Сеть ---"
    echo "IP-адрес: $(hostname -I | awk '{print $1}')"
    echo "Шлюз:     $(ip -4 route show default | awk 'NR == 1 {print $3}')"
    echo "DNS:      $(awk '$1 == "nameserver" {print $2}' /etc/resolv.conf | paste -sd ' ' -)"
    echo

    CPU=$(LC_ALL=C vmstat 1 2 | awk 'END {print 100 - $15}')
    RAM=$(LC_ALL=C free | awk '/^Mem:/ {printf "%d", $3 / $2 * 100}')
    DISK=$(LC_ALL=C df -P / | awk 'NR == 2 {sub(/%$/, "", $5); print $5}')

    echo "--- Ресурсы ---"
    echo "CPU:  ${CPU}% (порог ${CPU_LIMIT}%)"
    echo "RAM:  ${RAM}% (порог ${RAM_LIMIT}%)"
    echo "Disk: ${DISK}% (порог ${DISK_LIMIT}%)"

    if [ "$CPU" -ge "$CPU_LIMIT" ]; then
        echo "ВНИМАНИЕ: высокая загрузка CPU"
    fi
    if [ "$RAM" -ge "$RAM_LIMIT" ]; then
        echo "ВНИМАНИЕ: высокая загрузка RAM"
    fi
    if [ "$DISK" -ge "$DISK_LIMIT" ]; then
        echo "ВНИМАНИЕ: диск почти заполнен"
    fi
    echo

    echo "--- Топ-5 процессов по памяти ---"
    ps -eo pid,user,%mem,comm --sort=-%mem | head -n 6
    echo

    echo "--- Состояние служб ---"
    for service in "${SERVICES[@]}"; do
        printf '%s: %s\n' "$service" "$(systemctl is-active "$service")"
    done
    echo

    echo "--- Пользователи с UID >= 1000 ---"
    awk -F: '$3 >= 1000 {printf "%s (UID=%s)\n", $1, $3}' /etc/passwd
    echo

    echo "--- Члены группы sudo ---"
    getent group sudo | cut -d: -f4
} | tee "$REPORT"

if [ "$?" -ne 0 ]; then
    echo "Не удалось сохранить отчёт: $REPORT" >&2
    exit 1
fi

printf '\nОтчёт сохранён: %s\n' "$REPORT"
