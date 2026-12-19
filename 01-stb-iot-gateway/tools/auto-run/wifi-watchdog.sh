#!/usr/bin/env bash
# ==============================================================================
# Watchdog Wi-Fi, Tailscale, dan Node-RED untuk STB HG680P
# Menjamin gateway pulih otomatis setelah mati listrik / router restart.
# ==============================================================================
set -uo pipefail

ENV_FILE="/etc/stb-gateway.env"
if [[ -f "${ENV_FILE}" ]]; then
    # shellcheck disable=SC1090
    source "${ENV_FILE}"
fi

WIFI_INTERFACE="${WIFI_INTERFACE:-wlan0}"
WIFI_SSID="${WIFI_SSID:-}"

# 1. Pastikan driver Wi-Fi termuat dan interface UP
if ! ip link show "${WIFI_INTERFACE}" >/dev/null 2>&1; then
    logger -t stb-watchdog "Interface ${WIFI_INTERFACE} tidak ditemukan, mencoba modprobe 8189fs..."
    modprobe 8189fs 2>/dev/null || true
    sleep 2
fi

# 2. Pastikan Wi-Fi tersambung (jika router menyala belakangan setelah listrik hidup)
if command -v nmcli >/dev/null 2>&1; then
    STATE="$(nmcli -t -f DEVICE,STATE device status | awk -F: -v dev="${WIFI_INTERFACE}" '$1==dev {print $2}')"
    if [[ "${STATE}" != "connected" ]]; then
        logger -t stb-watchdog "Wi-Fi ${WIFI_INTERFACE} status='${STATE}', mencoba reconnect..."
        rfkill unblock wifi 2>/dev/null || true
        nmcli device set "${WIFI_INTERFACE}" managed yes 2>/dev/null || true
        if [[ -n "${WIFI_SSID}" && "${WIFI_SSID}" != "NAMA_WIFI_ANDA" ]]; then
            nmcli connection up "${WIFI_SSID}" 2>/dev/null || nmcli device connect "${WIFI_INTERFACE}" 2>/dev/null || true
        else
            nmcli device connect "${WIFI_INTERFACE}" 2>/dev/null || true
        fi
    fi
fi

# 3. Pastikan Tailscale daemon aktif
if ! systemctl is-active --quiet tailscaled; then
    logger -t stb-watchdog "tailscaled mati, menyalakan kembali..."
    systemctl restart tailscaled || true
fi

# 4. Pastikan Node-RED aktif
if ! systemctl is-active --quiet nodered; then
    logger -t stb-watchdog "nodered service mati, menyalakan kembali..."
    systemctl restart nodered || true
fi
