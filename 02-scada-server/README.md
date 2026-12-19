# 02 - SCADA Server (Broker, Database, API/WebSocket, Grafana & Web UI)

Folder ini berisi seluruh stack sisi **Server** yang menerima data MQTT dari **STB HG680P IoT Gateway** melalui VPN **Tailscale**, menyimpannya ke **TimescaleDB**, dan menampilkannya secara real-time melalui **Grafana** serta **SCADA Web UI/UX**.

## Komponen Stack

| Layanan | Port | Fungsi |
|---------|------|--------|
| **Tailscale VPN** | - | Jaringan privat terenkripsi antara STB (Wi-Fi) dan Server |
| **EMQX Broker** | `1883` (MQTT), `18083` (Dashboard) | Menerima data telemetry dari STB (`scada/+/telemetry`) |
| **TimescaleDB** | `5432` (PostgreSQL) | Penyimpanan time-series data sensor 4-20mA & pulse |
| **Backend API & WS** | `8000` (FastAPI) | Subscriber MQTT -> DB, REST API historis, & WebSocket real-time |
| **Grafana** | `3000` | Visualisasi grafik historis, gauge & alerting |
| **SCADA Web UI/UX** | `8080` (Nginx + HMI Web) | Tampilan operator real-time (Gauge 4-20mA, Pulse, Status Gateway) |

## Cara Menjalankan di Server (Linux / Ubuntu / Debian)

```bash
cd 02-scada-server
cp .env.example .env
nano .env   # Atur TAILSCALE_AUTHKEY & password database
chmod +x install-server.sh
sudo ./install-server.sh
```

Atau jika Docker & Tailscale sudah terpasang di server:
```bash
docker compose up -d --build
```

## Akses Layanan Setelah Berjalan

- **SCADA Web UI/UX:** `http://localhost:8080` (atau `http://<IP_TAILSCALE_SERVER>:8080`)
- **Grafana:** `http://localhost:3000` (user: `admin`, password di `.env`)
- **EMQX Dashboard:** `http://localhost:18083` (user: `admin`, password di `.env`)
- **REST API Docs (Swagger):** `http://localhost:8000/docs`
