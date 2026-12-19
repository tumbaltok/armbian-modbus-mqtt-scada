#!/usr/bin/env bash
# ==============================================================================
# Download Armbian Image terbaru untuk STB HG680P (Amlogic S905X)
# Sumber GitHub: https://github.com/ophub/amlogic-s9xxx-armbian
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT_DIR="${SCRIPT_DIR}/downloads"
mkdir -p "${OUT_DIR}"

echo "[INFO] Mengambil daftar release terbaru dari ophub/amlogic-s9xxx-armbian..."

RELEASE_JSON=$(curl -fsSL "https://api.github.com/repos/ophub/amlogic-s9xxx-armbian/releases/latest")

# Cari asset untuk s905x (prioritaskan debian bookworm server)
DOWNLOAD_URL=$(echo "${RELEASE_JSON}" | grep -oE '"browser_download_url":\s*"[^"]+s905x[^"]*bookworm[^"]*\.img\.(gz|xz)"' | head -n 1 | cut -d'"' -f4 || true)

if [[ -z "${DOWNLOAD_URL}" ]]; then
    DOWNLOAD_URL=$(echo "${RELEASE_JSON}" | grep -oE '"browser_download_url":\s*"[^"]+s905x[^"]*\.img\.(gz|xz)"' | head -n 1 | cut -d'"' -f4 || true)
fi

if [[ -z "${DOWNLOAD_URL}" ]]; then
    echo "[WARN] Tidak menemukan URL otomatis untuk s905x di release terbaru."
    echo "       Silakan unduh manual dari: https://github.com/ophub/amlogic-s9xxx-armbian/releases"
    exit 1
fi

FILENAME="$(basename "${DOWNLOAD_URL}")"
echo "[INFO] Mengunduh: ${FILENAME}"
echo "[INFO] URL      : ${DOWNLOAD_URL}"

curl -fL --progress-bar "${DOWNLOAD_URL}" -o "${OUT_DIR}/${FILENAME}"

echo ""
echo "[OK] Selesai diunduh ke: ${OUT_DIR}/${FILENAME}"
echo "     Ekstrak dan flash ke MicroSD dengan BalenaEtcher / Rufus."
echo "     Ikuti langkah DTB di: ${SCRIPT_DIR}/FLASHING-GUIDE.md"
