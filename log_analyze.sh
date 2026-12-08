#!/bin/bash
# ЛР6. Анализ журнала аутентификации. Вариант 12.

set -euo pipefail

LOG="${1:-auth_sample.log}"
LIMIT=4

if [ ! -f "$LOG" ] || [ ! -r "$LOG" ]; then
    printf 'Не удалось прочитать файл: %s\n' "$LOG" >&2
    exit 1
fi

awk '
    /sshd\[[0-9]+\]: Failed password / { failed++ }
    /sshd\[[0-9]+\]: Accepted / { accepted++ }
    END {
        printf "Всего неудачных попыток входа: %d\n", failed
        printf "Успешных входов: %d\n", accepted
    }
' "$LOG"

IP_COUNTS=$(awk '
    /sshd\[[0-9]+\]: Failed password / {
        for (i = 1; i + 2 <= NF; i++) {
            if ($i == "from" && $(i + 2) == "port") {
                print $(i + 1)
                break
            }
        }
    }
' "$LOG" | sort | uniq -c | sort -k1,1nr -k2,2)

echo
echo "Топ IP-адресов по неудачным попыткам:"
printf '%s\n' "$IP_COUNTS"

echo
echo "Попытки входа под несуществующими пользователями:"
awk '
    /sshd\[[0-9]+\]: Failed password for invalid user / {
        for (i = 1; i + 2 <= NF; i++) {
            if ($i == "invalid" && $(i + 1) == "user") {
                print $(i + 2)
                break
            }
        }
    }
' "$LOG" | sort -u

echo
printf 'Кандидаты на блокировку (от %d неудачных попыток):\n' "$LIMIT"
printf '%s\n' "$IP_COUNTS" | awk -v limit="$LIMIT" '
    NF >= 2 && $1 >= limit {
        printf "%s — %d\n", $2, $1
        found = 1
    }
    END {
        if (!found) print "Кандидатов нет."
    }
'

echo
echo "Попытки sudo без прав:"
awk '
    /sudo:/ && /NOT in sudoers/ {
        print
        found = 1
    }
    END {
        if (!found) print "Таких попыток не найдено."
    }
' "$LOG"
