#!/bin/sh

# Homer 环境变量替换 + 启动脚本

CONFIG_FILE="/www/assets/config.yml"
TEMPLATE_FILE="/www/assets/config.yml.template"

# 用 envsubst 替换 ${VAR}
# 只替换模板里以 ${VAR} 引用的变量，避免误伤配置值里的字面量 $
replace_env_vars() {
    src="$TEMPLATE_FILE"
    [ -f "$src" ] || src="$CONFIG_FILE"
    [ -f "$src" ] || return 0

    # 提取 ${VAR} 引用的变量名，构造 envsubst 的 SHELL_FORMAT
    fmt=$(grep -oE '\$\{[A-Za-z_][A-Za-z0-9_]*' "$src" | sed 's/\${/\$/' | sort -u | tr '\n' ' ')

    # 没有 ${VAR} 引用就无需替换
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

# 默认资源配置（原始逻辑）
if [ "${INIT_ASSETS}" = "1" ] && [ ! -f "/www/assets/config.yml" ]; then
    echo "No configuration found, installing default config & assets"
    if [ -w "/www/assets/" ]; then
        while true; do echo n; done | cp -Ri /www/default-assets/* /www/assets/
        yes n | cp -i /www/default-assets/config.yml.dist /www/assets/config.yml
    else
        echo "Assets directory not writable, skipping default config install."
    fi
fi

# 替换环境变量
replace_env_vars

# 启动服务
echo "Starting webserver"
exec 3>&1
exec lighttpd -D -f /lighttpd.conf
