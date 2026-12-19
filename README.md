# Industrial IoT Gateway & SCADA System (STB HG680P + Armbian + EMQX + TimescaleDB + Grafana + Web UI)

Repositori modular untuk membangun sistem **IIoT / SCADA** dari nol menggunakan **STB FiberHome HG680P** (Armbian Linux ARM64) sebagai **IoT Gateway** via **Wi-Fi + Tailscale VPN**, yang membaca sensor **4–20mA / Pulse Generator** melalui **Modbus RTU (RS485)** dan mengirimkannya ke **SCADA Server** melalui protokol **MQTT (EMQX)** untuk disimpan di **TimescaleDB** serta ditampilkan secara real-time di **Grafana** dan **Web UI/UX**.

> **Panduan Instalasi Lengkap Step-by-Step:** Lihat [GUIDE.md](./GUIDE.md) untuk instruksi detail mulai dari wiring hardware, flashing Armbian, instalasi STB & Server, hingga uji auto-run pasca mati listrik.

---

## Arsitektur & Topologi Sistem

```
[Power Supply 24V DC]
        │
        ├──► [Signal Generator 4-20mA / Pulse Generator]
        │           │ (Loop Arus 4-20mA / Sinyal Pulse)
        │           ▼
        └──► [Modbus RTU Analog Input 4-20mA]
                    │ (Kabel Twisted Pair RS485: A+ / B-)
                    ▼
             [USB to RS485 Converter (Linux)]
                    │ (USB Port -> /dev/ttyRS485)
                    ▼
     ┌─────────────────────────────────────────┐
     │   01-stb-iot-gateway (STB HG680P)       │
     │   - OS       : Armbian ARM64 (S905X)    │
     │   - Network  : Wi-Fi (RTL8189FS)        │
     │   - VPN      : Tailscale                │
     │   - Gateway  : Node-RED + Modbus RTU    │
     │   - Auto-Run : Systemd + Watchdog       │
     └──────────────────┬──────────────────────┘
                        │ MQTT (Port 1883 via Tailscale VPN over Wi-Fi)
                        ▼
     ┌─────────────────────────────────────────┐
     │   02-scada-server (Sisi Server)         │
     │   - VPN      : Tailscale                │
     │   - Broker   : EMQX (MQTT)              │
     │   - Database : TimescaleDB (PostgreSQL) │
     │   - Bridge   : FastAPI (REST + WS)      │
     │   - Visual   : Grafana & SCADA Web UI   │
     └─────────────────────────────────────────┘
```

---

## Struktur Repositori

Project ini dipisahkan menjadi **2 folder utama** sesuai peran perangkat:

1. **[`01-stb-iot-gateway/`](./01-stb-iot-gateway/)** — Untuk **STB HG680P** (tugasnya murni sebagai IoT Gateway: baca Modbus RTU, konversi sinyal 4-20mA / Pulse, dan kirim via MQTT ke server melalui Wi-Fi + Tailscale). Di dalamnya dipisahkan lagi menjadi:
   - `os/` — Script & panduan OS Armbian HG680P, perbaikan DTB, driver Wi-Fi `RTL8189FS`, dan konfigurasi permanen USB-to-RS485 (`/dev/ttyRS485`).
   - `tools/` — Installer Tailscale VPN, Node-RED (`node-red-contrib-modbus` + `flows.json` siap pakai), serta **Systemd Auto-Run & Watchdog** agar otomatis berjalan kembali saat listrik padam dan menyala lagi.
2. **[`02-scada-server/`](./02-scada-server/)** — Untuk **Sisi Server** yang menerima data MQTT dari STB dan menampilkannya ke operator:
   - `mqtt-emqx/` — Broker MQTT EMQX.
   - `database-timescaledb/` — Skema Hypertable TimescaleDB & retensi data.
   - `backend-api-ws/` — Bridge **REST API & WebSocket** (FastAPI + MQTT Subscriber + TimescaleDB).
   - `grafana/` — Datasource & Dashboard Grafana ter-provision otomatis.
   - `web-ui/` — **SCADA Web UI/UX** modern real-time (Gauge 4-20mA, Pulse Counter, Trend Chart, Status Alarm & Gateway).

---

## Daftar Perangkat Keras (Hardware)

| No | Perangkat | Fungsi |
|----|-----------|--------|
| 1 | **Power Supply 24V DC** | Catu daya untuk loop 4-20mA, Signal Generator, dan modul Modbus RTU Analog Input |
| 2 | **Signal Generator 4–20mA / Pulse Generator** | Simulasi / sumber sinyal sensor industri (arus 4–20mA atau pulse) |
| 3 | **Modbus RTU Analog Input 4–20mA** | Membaca sinyal analog 4–20mA / pulse dan mengubahnya menjadi register Modbus RTU |
| 4 | **Kabel Twisted Pair & Jumper** | Jalur diferensial RS485 (`A+` / `B-`) anti-noise dan wiring loop 24V DC |
| 5 | **USB to RS485 Converter (Linux)** | Antarmuka serial RS485 ke port USB STB (CH340 / FT232 / CP2102) |
| 6 | **STB FiberHome HG680P** | Perangkat IoT Gateway berbasis Amlogic S905X dengan Armbian OS (koneksi Wi-Fi) |

---

## Daftar Tools Open-Source (Referensi GitHub)

| Komponen | Repositori GitHub Open-Source | Peran |
|----------|-------------------------------|-------|
| **OS Armbian HG680P** | [ophub/amlogic-s9xxx-armbian](https://github.com/ophub/amlogic-s9xxx-armbian) | Image Armbian ARM64 untuk Amlogic S905X (`meson-gxl-s905x-hg680p.dtb` / `p212`) |
| **Panduan STB HG680P** | [hafidhh/B860H-HG680P-Armbian](https://github.com/hafidhh/B860H-HG680P-Armbian) | Referensi bootable, partisi & setup STB B860H/HG680P |
| **Driver Wi-Fi RTL8189FS** | [elsangithub/Driver_rtl8189fs_for_HG680P_Wifion](https://github.com/elsangithub/Driver_rtl8189fs_for_HG680P_Wifion) & [Ag2sap/HG680P-WiFi-Fix-Armbian-ARM64-RTL8189FS-Driver-Kernel-6.12](https://github.com/Ag2sap/HG680P-WiFi-Fix-Armbian-ARM64-RTL8189FS-Driver-Kernel-6.12) | Driver Wi-Fi internal SDIO HG680P agar bekerja stabil tanpa kabel LAN |
| **Node-RED** | [node-red/linux-installers](https://github.com/node-red/linux-installers) | Engine flow IoT Gateway + service `nodered.service` |
| **Node-RED Modbus** | [BiancoRoyal/node-red-contrib-modbus](https://github.com/BiancoRoyal/node-red-contrib-modbus) | Polling register Modbus RTU melalui `/dev/ttyRS485` |
| **Tailscale VPN** | [tailscale/tailscale](https://github.com/tailscale/tailscale) | Mesh VPN terenkripsi antara STB (Wi-Fi) dan Server |
| **EMQX Broker** | [emqx/emqx](https://github.com/emqx/emqx) | MQTT Broker high-performance |
| **TimescaleDB** | [timescale/timescaledb](https://github.com/timescale/timescaledb) | Time-series database berbasis PostgreSQL |
| **Grafana** | [grafana/grafana](https://github.com/grafana/grafana) | Dashboard visualisasi metrik & historis |

---

## Panduan Wiring Singkat (Hardware)

```text
+24V DC ──► (+) Signal Generator 4-20mA (-) ──► (AI+) Modul Modbus RTU (AI-) ──► 0V/GND PSU
+24V DC ──► (VCC) Modul Modbus RTU (GND) ──► 0V/GND PSU

Modul Modbus RTU [A+] ══════ (Twisted Pair) ══════► [A+ / D+] USB-to-RS485 ──► USB STB HG680P
Modul Modbus RTU [B-] ══════ (Twisted Pair) ══════► [B- / D-] USB-to-RS485
```

> [!IMPORTANT]
> Pastikan **Ground (0V)** Power Supply 24V terhubung dengan benar sesuai datasheet modul Analog Input Anda (umumnya loop 2-wire atau 3-wire), dan selalu sambungkan kabel RS485 `A+` ke `A+` serta `B-` ke `B-` menggunakan kabel *twisted pair*.

---

## Langkah Cepat Penggunaan

### A. Sisi Server (`02-scada-server`)
```bash
git clone https://github.com/tumbaltok/armbian-modbus-mqtt-scada.git
cd armbian-modbus-mqtt-scada/02-scada-server
cp .env.example .env
# Edit .env (isi TAILSCALE_AUTHKEY & password database)
chmod +x install-server.sh
sudo ./install-server.sh
```
Catat **IP Tailscale Server** (mis. `100.x.y.z`) dengan perintah `tailscale ip -4`.

### B. Sisi STB HG680P (`01-stb-iot-gateway`)
Setelah STB terpasang Armbian (lihat `01-stb-iot-gateway/os/armbian/FLASHING-GUIDE.md`):
```bash
git clone https://github.com/tumbaltok/armbian-modbus-mqtt-scada.git
cd armbian-modbus-mqtt-scada/01-stb-iot-gateway
cp .env.example .env
# Edit .env (isi WIFI_SSID, WIFI_PASSWORD, TAILSCALE_AUTHKEY, MQTT_BROKER_HOST=<IP_TAILSCALE_SERVER>)
chmod +x install-all.sh
sudo ./install-all.sh
```
Semua tools (**Driver Wi-Fi, USB RS485 udev, Tailscale, Node-RED + flows Modbus, dan Systemd Auto-Run**) akan langsung terpasang dan otomatis berjalan kembali setiap kali listrik padam lalu menyala lagi.
