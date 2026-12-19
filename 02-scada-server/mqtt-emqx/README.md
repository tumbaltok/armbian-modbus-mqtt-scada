# EMQX MQTT Broker

Konfigurasi EMQX 5.x untuk menerima data sensor dari STB HG680P.
- Port `1883`: MQTT TCP (digunakan oleh Node-RED di STB via Tailscale VPN)
- Port `8083`: MQTT over WebSocket
- Port `18083`: EMQX Web Dashboard (`admin` / `public` atau sesuai `.env`)

Topik standar yang digunakan:
- `scada/<gateway_id>/telemetry` — Data pengukuran 4-20mA, engineering value, pulse count, & status alarm.
- `scada/<gateway_id>/status` — Status koneksi gateway (`ONLINE`, `OFFLINE`, `MODBUS_ERROR`).

Secara default, service `backend-api-ws` otomatis men-subscribe topik tersebut, menyimpannya ke TimescaleDB, dan meneruskannya secara real-time ke Web UI melalui WebSocket. Jika Anda juga ingin memakai fitur **EMQX Data Integration** langsung ke TimescaleDB, lihat referensi GitHub resmi [`emqx/mqtt-to-timescaledb`](https://github.com/emqx/mqtt-to-timescaledb).
