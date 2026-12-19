#!/usr/bin/env bash
# ==============================================================================
# Installer Driver Wi-Fi Internal HG680P (Realtek RTL8189FS / RTL8189FTV SDIO)
# Sumber GitHub:
#   - https://github.com/elsangithub/Driver_rtl8189fs_for_HG680P_Wifion
#   - https://github.com/Ag2sap/HG680P-WiFi-Fix-Armbian-ARM64-RTL8189FS-Driver-Kernel-6.12
# ==============================================================================
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "[ERROR] Jalankan script ini sebagai root: sudo $0"
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_DIR="${SCRIPT_DIR}/src"
mkdir -p "${SRC_DIR}"

KERNEL_VER="$(uname -r)"
echo "[INFO] Kernel terdeteksi: ${KERNEL_VER}"

# Cek apakah modul 8189fs sudah aktif atau interface wlan0 sudah muncul
if lsmod | grep -qE '^8189fs\b' && ip link show wlan0 >/dev/null 2>&1; then
    echo "[OK] Driver 8189fs sudah aktif dan interface wlan0 sudah tersedia."
    exit 0
fi

echo "[INFO] Menginstall dependensi build DKMS & kernel headers..."
apt-get update -y
apt-get install -y --no-install-recommends \
    git build-essential dkms bc bison flex libssl-dev \
    wireless-tools wpasupplicant network-manager rfkill || true

# Coba install linux-headers sesuai kernel (armbian / ophub)
apt-get install -y "linux-headers-${KERNEL_VER}" || \
    apt-get install -y linux-headers-current-meson64 || \
    echo "[WARN] Paket linux-headers tidak ditemukan via apt; lanjut memeriksa /lib/modules/${KERNEL_VER}/build"

if [[ ! -d "/lib/modules/${KERNEL_VER}/build" ]]; then
    echo "[WARN] Kernel headers (/lib/modules/${KERNEL_VER}/build) tidak tersedia."
    echo "       Coba jalankan: armbian-config -> Software -> Headers, atau pastikan modul 8189fs sudah built-in di kernel ophub."
    modprobe 8189fs 2>/dev/null || true
    if ip link show wlan0 >/dev/null 2>&1; then
        echo "[OK] wlan0 terdeteksi menggunakan modul bawaan kernel."
        exit 0
    fi
    exit 1
fi

# Pilih repo sesuai versi kernel
KERNEL_MAJOR_MINOR="$(echo "${KERNEL_VER}" | cut -d. -f1,2)"
if dpkg --compare-versions "${KERNEL_MAJOR_MINOR}" ge "6.10"; then
    REPO_URL="https://github.com/Ag2sap/HG680P-WiFi-Fix-Armbian-ARM64-RTL8189FS-Driver-Kernel-6.12.git"
    REPO_DIR="${SRC_DIR}/HG680P-WiFi-Fix"
else
    REPO_URL="https://github.com/elsangithub/Driver_rtl8189fs_for_HG680P_Wifion.git"
    REPO_DIR="${SRC_DIR}/Driver_rtl8189fs"
fi

echo "[INFO] Mengambil driver dari GitHub: ${REPO_URL}"
if [[ -d "${REPO_DIR}/.git" ]]; then
    git -C "${REPO_DIR}" pull --ff-only || true
else
    rm -rf "${REPO_DIR}"
    git clone --depth 1 "${REPO_URL}" "${REPO_DIR}"
fi

cd "${REPO_DIR}"

if [[ -f "install.sh" ]]; then
    chmod +x install.sh
    ./install.sh
elif [[ -f "Makefile" ]]; then
    make -j"$(nproc)"
    make install
    depmod -a
else
    echo "[ERROR] Tidak menemukan install.sh maupun Makefile di ${REPO_DIR}"
    exit 1
fi

# Pastikan module 8189fs otomatis dimuat setiap kali STB boot
if ! grep -qx "8189fs" /etc/modules 2>/dev/null; then
    echo "8189fs" >> /etc/modules
fi

rfkill unblock wifi || true
modprobe 8189fs || true

echo "[OK] Driver Wi-Fi RTL8189FS selesai dipasang. Cek dengan: ip link show wlan0"
