#!/usr/bin/env bash
# ==============================================================================
# Installer Tailscale VPN untuk STB HG680P (Armbian ARM64)
# Sumber resmi: https://github.com/tailscale/tailscale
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

TAILSCALE_AUTHKEY="${TAILSCALE_AUTHKEY:-}"
TAILSCALE_HOSTNAME="${TAILSCALE_HOSTNAME:-stb-hg680p-gateway-01}"

if ! command -v tailscale >/dev/null 2>&1; then
    echo "[INFO] Menginstall Tailscale dari https://tailscale.com/install.sh ..."
    curl -fsSL https://tailscale.com/install.sh | sh
else
    echo "[INFO] Tailscale sudah terpasang: $(tailscale version | head -n 1)"
fi

systemctl enable --now tailscaled

if [[ -n "${TAILSCALE_AUTHKEY}" && "${TAILSCALE_AUTHKEY}" != "tskey-auth-XXXXXXXXXXXXXXXXXXXX" ]]; then
    echo "[INFO] Menghubungkan Tailscale secara otomatis (hostname: ${TAILSCALE_HOSTNAME})..."
    tailscale up \
        --auth-key="${TAILSCALE_AUTHKEY}" \
        --hostname="${TAILSCALE_HOSTNAME}" \
        --accept-routes
    echo "[OK] Tailscale aktif! IP Tailscale STB: $(tailscale ip -4 || echo 'pending')"
else
    echo "[WARN] TAILSCALE_AUTHKEY belum diisi di .env."
    echo "       Jalankan manual nanti dengan: sudo tailscale up --hostname=${TAILSCALE_HOSTNAME}"
fi
