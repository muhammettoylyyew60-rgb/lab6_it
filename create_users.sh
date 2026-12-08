#!/bin/bash
# ЛР6. Создание учётных записей сотрудников. Вариант 12.
# Запуск: sudo ./create_users.sh employees.csv

set -euo pipefail

if [ "$EUID" -ne 0 ]; then
    echo "Запустите скрипт через sudo." >&2
    exit 1
fi

FILE="${1:-employees.csv}"

if [ ! -f "$FILE" ] || [ ! -r "$FILE" ]; then
    printf 'Не удалось прочитать файл: %s\n' "$FILE" >&2
    exit 1
fi

if ! command -v openssl >/dev/null; then
    echo "Для генерации временных паролей требуется openssl." >&2
    exit 1
fi

{
    IFS= read -r header
    if [ "${header%$'\r'}" != "login,fullname,dept" ]; then
        echo "Ожидаемый заголовок CSV: login,fullname,dept" >&2
        exit 1
    fi

    while IFS=, read -r login fullname dept || [ -n "$login$fullname$dept" ]; do
        dept="${dept%$'\r'}"

        if [ -z "$login$fullname$dept" ]; then
            continue
        fi

        if [[ ! "$login" =~ ^[a-z][a-z0-9._-]*$ ||
              -z "$fullname" ||
              ! "$dept" =~ ^[a-z][a-z0-9_]*$ ]]; then
            printf '[ОШИБКА] Некорректная строка CSV: %s,%s,%s\n' \
                "$login" "$fullname" "$dept" >&2
            exit 1
        fi

        if id "$login" >/dev/null 2>&1; then
            printf '[ПРОПУСК] %s уже существует\n' "$login"
            continue
        fi

        group="dept_${dept}"
        if ! getent group "$group" >/dev/null; then
            groupadd "$group"
        fi

        password="Temp_$(openssl rand -hex 4)"
        useradd -m -s /bin/bash -c "$fullname" -G "$group" "$login"
        printf '%s:%s\n' "$login" "$password" | chpasswd
        chage -d 0 "$login"

        printf '[OK] %s (%s) -> группа %s\n' "$login" "$fullname" "$group"
    done
} < "$FILE"
