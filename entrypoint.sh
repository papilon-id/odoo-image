#!/bin/bash
set -euo pipefail

# Support reading secrets from mounted files (e.g. Podman/Docker secrets)
if [[ -v PASSWORD_FILE && -n "${PASSWORD_FILE}" ]]; then
    PASSWORD="$(< "${PASSWORD_FILE}")"
fi
if [[ -v ADMIN_PASSWD_FILE && -n "${ADMIN_PASSWD_FILE}" ]]; then
    ADMIN_PASSWD="$(< "${ADMIN_PASSWD_FILE}")"
fi

: "${HOST:=${DB_PORT_5432_TCP_ADDR:='db'}}"
: "${PORT:=${DB_PORT_5432_TCP_PORT:=5432}}"
: "${USER:=${DB_ENV_POSTGRES_USER:=${POSTGRES_USER:='odoo'}}}"
: "${PASSWORD:=${DB_ENV_POSTGRES_PASSWORD:=${POSTGRES_PASSWORD:='odoo'}}}"
: "${ODOO_RC:='/etc/odoo/odoo.conf'}"

# Inject admin_passwd into a runtime config copy when provided via env/secret
# (works even when /etc/odoo/odoo.conf is mounted read-only).
if [[ -n "${ADMIN_PASSWD:-}" ]] && ! grep -q -E '^\s*\badmin_passwd\b\s*=' "${ODOO_RC}" 2>/dev/null; then
    RUNTIME_RC="/tmp/odoo.conf"
    umask 077
    if [[ -r "${ODOO_RC}" ]]; then
        cp "${ODOO_RC}" "${RUNTIME_RC}"
    else
        printf '[options]\n' > "${RUNTIME_RC}"
    fi
    printf '\nadmin_passwd = %s\n' "${ADMIN_PASSWD}" >> "${RUNTIME_RC}"
    export ODOO_RC="${RUNTIME_RC}"
fi

DB_ARGS=()

check_config() {
    local param="$1"
    local value="$2"
    if grep -q -E "^\s*\b${param}\b\s*=" "${ODOO_RC}" 2>/dev/null; then
        value="$(grep -E "^\s*\b${param}\b\s*=" "${ODOO_RC}" | cut -d '=' -f2- | sed 's/["\n\r]//g' | xargs)"
    fi
    DB_ARGS+=("--${param}")
    DB_ARGS+=("${value}")
}

check_config "db_host" "${HOST}"
check_config "db_port" "${PORT}"
check_config "db_user" "${USER}"
check_config "db_password" "${PASSWORD}"

case "${1:-}" in
    -- | odoo)
        shift
        if [[ "${1:-}" == "scaffold" ]]; then
            exec /opt/odoo/venv/bin/python3 /opt/odoo/src/odoo-bin "$@"
        else
            /opt/odoo/venv/bin/python3 /usr/local/bin/wait-for-psql.py "${DB_ARGS[@]}" --timeout=30
            exec /opt/odoo/venv/bin/python3 /opt/odoo/src/odoo-bin "$@" "${DB_ARGS[@]}"
        fi
        ;;
    -*)
        /opt/odoo/venv/bin/python3 /usr/local/bin/wait-for-psql.py "${DB_ARGS[@]}" --timeout=30
        exec /opt/odoo/venv/bin/python3 /opt/odoo/src/odoo-bin "$@" "${DB_ARGS[@]}"
        ;;
    *)
        exec "$@"
        ;;
esac
