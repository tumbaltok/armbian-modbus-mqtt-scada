#!/usr/bin/env bash
# ==============================================================================
# MASTER INSTALLER - STB HG680P IoT GATEWAY (Armbian ARM64)
# Cukup jalankan satu perintah ini setelah git clone & mengisi .env:
#   sudo ./install-all.sh
# ==============================================================================
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "[ERROR] Jalankan script ini sebagai root: sudo $0"
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ ! -f "${SCRIPT_DIR}/.env" ]]; then
    echo "[ERROR] File ${SCRIPT_DIR}/.env tidak ditemukan!"
    echo "        Salin terlebih dahulu: cp .env.example .env && nano .env"
    exit 1
fi

echo "=================================================================="
echo "  STB HG680P IoT Gateway Setup (Wi-Fi + RS485 + Tailscale + NR)   "
echo "=================================================================="

# Beri izin eksekusi semua script
find "${SCRIPT_DIR}" -type f -name "*.sh" -exec chmod +x {} +

echo ""
echo "[1/5] Memasang Driver Wi-Fi Internal HG680P (RTL8189FS)..."
"${SCRIPT_DIR}/os/wifi-rtl8189fs/install-wifi-driver.sh" || echo "[WARN] Lanjut meski driver Wi-Fi butuh pengecekan DTB manual."

echo ""
echo "[2/5] Mengkonfigurasi Koneksi Wi-Fi (Auto-Connect tanpa LAN)..."
"${SCRIPT_DIR}/os/wifi-rtl8189fs/configure-wifi.sh" || echo "[WARN] Konfigurasi Wi-Fi dilewati/gagal, cek SSID & password di .env."

echo ""
echo "[3/5] Mengkonfigurasi USB-to-RS485 (/dev/ttyRS485)..."
"${SCRIPT_DIR}/os/usb-rs485/setup-rs485.sh"

echo ""
echo "[4/5] Menginstall Tailscale VPN & Node-RED + Modbus RTU..."
"${SCRIPT_DIR}/tools/tailscale/install-tailscale.sh"
"${SCRIPT_DIR}/tools/node-red/install-nodered.sh"

echo ""
echo "[5/5] Memasang Systemd Auto-Run & Watchdog Pasca Mati Listrik..."
"${SCRIPT_DIR}/tools/auto-run/install-autorun.sh"

echo ""
echo "=================================================================="
echo "  INSTALASI STB HG680P IoT GATEWAY SELESAI!                       "
echo "=================================================================="
echo "  Node-RED Editor : http://$(hostname -I | awk '{print $1}'):1880"
echo "  Tailscale IP    : $(tailscale ip -4 2>/dev/null || echo 'Cek: sudo tailscale status')"
echo "  RS485 Symlink   : /dev/ttyRS485"
echo "  Auto-Run        : nodered.service, tailscaled, wifi-watchdog.timer"
echo "=================================================================="
