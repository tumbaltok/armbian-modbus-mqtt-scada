#!/usr/bin/env bash
# ==============================================================================
# Konfigurasi Wi-Fi Otomatis via NetworkManager (Tanpa Kabel LAN)
# Mengaktifkan auto-connect saat boot & mematikan power saving Wi-Fi
# ==============================================================================
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "[ERROR] Jalankan script ini sebagai root: sudo $0"
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="${SCRIPT_DIR}/../../.env"
if [[ -f "${ENV_FILE}" ]]; then
    # shellcheck disable=SC1090
    source "${ENV_FILE}"
fi

WIFI_SSID="${WIFI_SSID:-}"
WIFI_PASSWORD="${WIFI_PASSWORD:-}"
WIFI_INTERFACE="${WIFI_INTERFACE:-wlan0}"

if [[ -z "${WIFI_SSID}" || "${WIFI_SSID}" == "NAMA_WIFI_ANDA" ]]; then
    echo "[WARN] WIFI_SSID belum diisi di .env. Melewati konfigurasi Wi-Fi otomatis."
    exit 0
fi

apt-get install -y --no-install-recommends network-manager rfkill || true
systemctl enable --now NetworkManager
rfkill unblock wifi || true

# Nonaktifkan Wi-Fi Power Saving agar koneksi MQTT tidak putus-putus saat idle
mkdir -p /etc/NetworkManager/conf.d
cat <<'EOF' > /etc/NetworkManager/conf.d/default-wifi-powersave-off.conf
[connection]
wifi.powersave = 2
EOF

systemctl reload NetworkManager || true

# Hapus profil lama dengan nama yang sama jika ada, lalu buat ulang dengan autoconnect
if nmcli connection show "${WIFI_SSID}" >/dev/null 2>&1; then
    nmcli connection delete "${WIFI_SSID}" || true
fi

echo "[INFO] Menghubungkan ${WIFI_INTERFACE} ke Wi-Fi '${WIFI_SSID}'..."
nmcli device wifi rescan ifname "${WIFI_INTERFACE}" || true
sleep 2

if [[ -n "${WIFI_PASSWORD}" ]]; then
    nmcli device wifi connect "${WIFI_SSID}" password "${WIFI_PASSWORD}" ifname "${WIFI_INTERFACE}" name "${WIFI_SSID}"
else
    nmcli device wifi connect "${WIFI_SSID}" ifname "${WIFI_INTERFACE}" name "${WIFI_SSID}"
fi

# Pastikan autoconnect prioritas tinggi & retry tanpa batas saat listrik kembali menyala
nmcli connection modify "${WIFI_SSID}" \
    connection.autoconnect yes \
    connection.autoconnect-retries 0 \
    connection.autoconnect-priority 100

echo "[OK] Wi-Fi '${WIFI_SSID}' dikonfigurasi dengan auto-connect permanen."
nmcli -t -f DEVICE,STATE,CONNECTION device status
