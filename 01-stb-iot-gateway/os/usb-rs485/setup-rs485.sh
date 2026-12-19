#!/usr/bin/env bash
# ==============================================================================
# Setup USB to RS485 Converter di Armbian Linux
# - Menghapus brltty (sering bentrok dengan chip CH340/CH341)
# - Memasang udev rules agar device selalu muncul di /dev/ttyRS485
# - Memberikan izin grup dialout untuk user Node-RED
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

GATEWAY_USER="${GATEWAY_USER:-root}"

echo "[INFO] Memeriksa & menghapus brltty (jika ada) agar CH340 tidak terblokir..."
if dpkg -l | grep -qE '^ii\s+brltty'; then
    apt-get remove -y brltty || true
fi

echo "[INFO] Memasang udev rules -> /etc/udev/rules.d/99-usb-rs485.rules"
cp "${SCRIPT_DIR}/99-usb-rs485.rules" /etc/udev/rules.d/99-usb-rs485.rules
chmod 644 /etc/udev/rules.d/99-usb-rs485.rules

# Tambahkan user ke grup dialout dan tty
usermod -aG dialout,tty "${GATEWAY_USER}" || true

# Pastikan modul kernel usbserial / ch341 / ftdi_sio aktif
modprobe ch341 2>/dev/null || true
modprobe ftdi_sio 2>/dev/null || true
modprobe cp210x 2>/dev/null || true

udevadm control --reload-rules
udevadm trigger

echo "[OK] Setup USB-to-RS485 selesai."
if [[ -e /dev/ttyRS485 ]]; then
    echo "[OK] Perangkat terdeteksi di: $(readlink -f /dev/ttyRS485) -> /dev/ttyRS485"
else
    echo "[INFO] Colokkan USB-to-RS485 converter, lalu verifikasi dengan: ls -l /dev/ttyRS485"
fi
