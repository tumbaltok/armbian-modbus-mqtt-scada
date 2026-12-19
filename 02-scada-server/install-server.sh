#!/usr/bin/env bash
# ==============================================================================
# Installer SCADA Server (Tailscale + Docker Compose Stack)
# Menjalankan EMQX, TimescaleDB, FastAPI REST/WebSocket, Grafana, dan Web UI
# dengan restart policy unless-stopped (otomatis hidup saat server menyala).
# ==============================================================================
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "[ERROR] Jalankan script ini sebagai root: sudo $0"
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="${SCRIPT_DIR}/.env"

if [[ ! -f "${ENV_FILE}" ]]; then
    echo "[INFO] Membuat .env dari .env.example..."
    cp "${SCRIPT_DIR}/.env.example" "${ENV_FILE}"
fi

# shellcheck disable=SC1090
source "${ENV_FILE}"

# 1. Install Docker jika belum ada
if ! command -v docker >/dev/null 2>&1; then
    echo "[INFO] Menginstall Docker Engine & Docker Compose plugin..."
    curl -fsSL https://get.docker.com | sh
fi
systemctl enable --now docker

# 2. Install & nyalakan Tailscale VPN
if ! command -v tailscale >/dev/null 2>&1; then
    echo "[INFO] Menginstall Tailscale..."
    curl -fsSL https://tailscale.com/install.sh | sh
fi
systemctl enable --now tailscaled

TAILSCALE_AUTHKEY="${TAILSCALE_AUTHKEY:-}"
TAILSCALE_HOSTNAME="${TAILSCALE_HOSTNAME:-scada-server-01}"
if [[ -n "${TAILSCALE_AUTHKEY}" && "${TAILSCALE_AUTHKEY}" != "tskey-auth-XXXXXXXXXXXXXXXXXXXX" ]]; then
    tailscale up --auth-key="${TAILSCALE_AUTHKEY}" --hostname="${TAILSCALE_HOSTNAME}" --accept-routes
fi

# 3. Jalankan stack Docker Compose
cd "${SCRIPT_DIR}"
echo "[INFO] Membangun dan menjalankan container SCADA Server..."
docker compose up -d --build

echo ""
echo "=================================================================="
echo "  SCADA SERVER BERHASIL DIJALANKAN!                               "
echo "=================================================================="
echo "  Tailscale IP Server : $(tailscale ip -4 2>/dev/null || echo 'Jalankan: sudo tailscale up')"
echo "  SCADA Web UI/UX     : http://localhost:8080"
echo "  Grafana Dashboard   : http://localhost:3000"
echo "  EMQX Dashboard      : http://localhost:18083"
echo "  REST API Docs       : http://localhost:8000/docs"
echo "=================================================================="
echo "  Catatan: Gunakan IP Tailscale Server di file .env STB HG680P!"
echo "=================================================================="
