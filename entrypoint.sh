#!/bin/sh

# Homer 环境变量替换（fork 功能）：若存在 config.yml.template，用 envsubst 把其中
# ${VAR} 形式的引用替换为容器环境变量值，生成正式的 config.yml。
# 只替换模板里实际引用的变量名，避免误伤配置值里的字面量 $。
CONFIG_FILE="/www/assets/config.yml"
TEMPLATE_FILE="/www/assets/config.yml.template"

replace_env_vars() {
    src="$TEMPLATE_FILE"
    [ -f "$src" ] || src="$CONFIG_FILE"
    [ -f "$src" ] || return 0

    fmt=$(grep -oE '\$\{[A-Za-z_][A-Za-z0-9_]*' "$src" | sed 's/\${/\$/' | sort -u | tr '\n' ' ')

    if [ -z "$fmt" ]; then
        [ -f "$TEMPLATE_FILE" ] && cp "$TEMPLATE_FILE" "$CONFIG_FILE"
        return 0
    fi

    if [ -f "$TEMPLATE_FILE" ]; then
        envsubst "$fmt" < "$TEMPLATE_FILE" > "$CONFIG_FILE"
        echo "[Homer] Environment variables replaced from template"
    else
        tmp=$(mktemp)
        envsubst "$fmt" < "$CONFIG_FILE" > "$tmp"
        if cat "$tmp" > "$CONFIG_FILE" 2>/dev/null; then
            echo "[Homer] Environment variables replaced in-place"
        else
            echo "[Homer] Warning: Could not replace env vars in-place (read-only mount?)"
        fi
        rm -f "$tmp"
    fi
}

# Default assets & example configuration installation
if [ -d "/www/assets/config.yml" ]; then
    echo "/www/assets/config.yml is a directory: Docker creates one when a mounted file is missing on the host."
    echo "Create config.yml on the host, remove the directory, then restart the container."
elif [ "${INIT_ASSETS}" = "1" ] && [ ! -f "/www/assets/config.yml" ]; then
    echo "No configuration found, installing default config & assets"
    if probe=$(mktemp /www/assets/.write-test.XXXXXX 2>/dev/null); then
        rm -f "${probe}"
        find /www/default-assets -type f | while read -r src; do
            dst="/www/assets/${src#/www/default-assets/}"
            if [ ! -e "${dst}" ] && [ ! -L "${dst}" ]; then
                mkdir -p "$(dirname "${dst}")"
                cp "${src}" "${dst}"
            fi
        done
        if [ ! -e /www/assets/config.yml ] && [ ! -L /www/assets/config.yml ]; then
            cp /www/default-assets/config.yml.dist /www/assets/config.yml
        fi
    else
        echo "Assets directory not writable, skipping default config install."
        echo "/www/assets is owned by $(stat -c %u:%g /www/assets) and Homer runs as $(id -u):$(id -g). Make the directory writable for that user and check it is not mounted read-only (Docker creates a missing host directory as root), run the container with the user option set to its owner, or skip default assets install by setting the INIT_ASSETS env var to 0."
    fi
fi

# 替换环境变量（在默认配置安装之后、服务启动之前执行）
replace_env_vars

echo "Starting webserver"
exec 3>&1
exec lighttpd -D -f /lighttpd.conf
