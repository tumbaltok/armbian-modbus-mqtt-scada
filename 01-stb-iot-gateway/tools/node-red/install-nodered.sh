#!/usr/bin/env bash
# ==============================================================================
# Installer Node-RED + node-red-contrib-modbus untuk STB HG680P
# Menggunakan official installer: https://github.com/node-red/linux-installers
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
USER_HOME="$(eval echo "~${GATEWAY_USER}")"
NODERED_DIR="${USER_HOME}/.node-red"

echo "[INFO] Menginstall dependensi build native serialport & Node-RED..."
apt-get update -y
apt-get install -y --no-install-recommends curl build-essential python3 make g++ git

if ! command -v node-red >/dev/null 2>&1; then
    echo "[INFO] Menjalankan official installer node-red/linux-installers..."
    bash <(curl -sL https://github.com/node-red/linux-installers/releases/latest/download/install-update-nodered-deb) \
        --confirm-install \
        --confirm-root \
        --nodered-user="${GATEWAY_USER}" \
        --node20
else
    echo "[INFO] Node-RED sudah terpasang: $(node-red --version || true)"
fi

mkdir -p "${NODERED_DIR}"

echo "[INFO] Memasang package.json, settings.js, dan flows.json ke ${NODERED_DIR}..."
cp "${SCRIPT_DIR}/package.json" "${NODERED_DIR}/package.json"
cp "${SCRIPT_DIR}/settings.js" "${NODERED_DIR}/settings.js"
cp "${SCRIPT_DIR}/flows.json" "${NODERED_DIR}/flows.json"

echo "[INFO] Menginstall node-red-contrib-modbus (membutuhkan beberapa menit di ARM64)..."
cd "${NODERED_DIR}"
npm install --unsafe-perm --no-audit --no-fund

chown -R "${GATEWAY_USER}:${GATEWAY_USER}" "${NODERED_DIR}"

echo "[OK] Node-RED & node-red-contrib-modbus berhasil dipasang di ${NODERED_DIR}"
