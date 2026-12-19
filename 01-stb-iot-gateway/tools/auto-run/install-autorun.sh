#!/usr/bin/env bash
# ==============================================================================
# Pasang Auto-Run & Auto-Recovery pasca Listrik Mati (Systemd + Watchdog)
# ==============================================================================
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "[ERROR] Jalankan script ini sebagai root: sudo $0"
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_SRC="${SCRIPT_DIR}/../../.env"
ENV_TARGET="/etc/stb-gateway.env"

if [[ -f "${ENV_SRC}" ]]; then
    # shellcheck disable=SC1090
    source "${ENV_SRC}"
    cp "${ENV_SRC}" "${ENV_TARGET}"
    chmod 600 "${ENV_TARGET}"
else
    echo "[WARN] File .env tidak ditemukan di ${ENV_SRC}; buat .env terlebih dahulu untuk konfigurasi lengkap."
    touch "${ENV_TARGET}"
fi

GATEWAY_USER="${GATEWAY_USER:-root}"
USER_HOME="$(eval echo "~${GATEWAY_USER}")"

echo "[INFO] Memasang systemd service untuk Node-RED..."
sed -e "s|^User=.*|User=${GATEWAY_USER}|" \
    -e "s|^Group=.*|Group=${GATEWAY_USER}|" \
    -e "s|^WorkingDirectory=.*|WorkingDirectory=${USER_HOME}/.node-red|" \
    "${SCRIPT_DIR}/nodered.service" > /etc/systemd/system/nodered.service

echo "[INFO] Memasang Wi-Fi & Gateway Watchdog timer..."
cp "${SCRIPT_DIR}/wifi-watchdog.sh" /usr/local/bin/stb-wifi-watchdog.sh
chmod +x /usr/local/bin/stb-wifi-watchdog.sh
cp "${SCRIPT_DIR}/wifi-watchdog.service" /etc/systemd/system/wifi-watchdog.service
cp "${SCRIPT_DIR}/wifi-watchdog.timer" /etc/systemd/system/wifi-watchdog.timer

# Aktifkan NetworkManager-wait-online agar service tidak balapan sebelum Wi-Fi siap
systemctl enable NetworkManager-wait-online.service 2>/dev/null || true

# Aktifkan Hardware Watchdog systemd jika perangkat /dev/watchdog tersedia
if [[ -e /dev/watchdog ]]; then
    mkdir -p /etc/systemd/system.conf.d
    cat <<'EOF' > /etc/systemd/system.conf.d/99-watchdog.conf
[Manager]
RuntimeWatchdogSec=30s
RebootWatchdogSec=2min
EOF
    echo "[OK] Hardware watchdog (/dev/watchdog) diaktifkan (30s)."
fi

systemctl daemon-reload
systemctl enable tailscaled || true
systemctl enable --now nodered.service
systemctl enable --now wifi-watchdog.timer

echo "[OK] Auto-run selesai dipasang!"
echo "     Cek status:"
echo "       systemctl status nodered --no-pager"
echo "       systemctl status tailscaled --no-pager"
echo "       systemctl list-timers wifi-watchdog.timer --no-pager"
