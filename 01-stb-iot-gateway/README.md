# 01 - STB HG680P IoT Gateway (Armbian ARM64)

Folder ini berisi semua kebutuhan untuk mengubah **STB FiberHome HG680P** menjadi **IoT Gateway** berbasis **Armbian** dengan koneksi **Wi-Fi** (tanpa LAN), terhubung VPN **Tailscale**, membaca sensor **4-20mA / Pulse Generator** via **Modbus RTU (USB-to-RS485)**, dan mengirimkan datanya melalui **MQTT** ke SCADA Server.

## Struktur Folder

- `os/` — Persiapan sistem operasi Armbian HG680P, DTB, driver Wi-Fi (`RTL8189FS`), serta aturan USB-to-RS485 (`/dev/ttyRS485`).
- `tools/` — Instalasi **Tailscale**, **Node-RED + `node-red-contrib-modbus`**, `flows.json` siap pakai, dan **Auto-Run Systemd + Watchdog** agar otomatis aktif setelah listrik mati.
- `install-all.sh` — Script instalasi otomatis satu perintah setelah `git clone` di STB.

## Cara Install Cepat di STB (Setelah Armbian Boot)

```bash
cd 01-stb-iot-gateway
cp .env.example .env
nano .env   # Isi SSID WiFi, Password WiFi, Tailscale AuthKey, & IP Tailscale Server
chmod +x install-all.sh
sudo ./install-all.sh
```

> [!TIP]
> Jika saat setup awal STB belum ada internet via Wi-Fi, Anda dapat mengaktifkan tethering USB HP sementara atau menjalankan `sudo ./os/wifi-rtl8189fs/install-wifi-driver.sh` & `sudo ./os/wifi-rtl8189fs/configure-wifi.sh` terlebih dahulu, baru cabut kabel lain dan biarkan STB berjalan full **Wi-Fi**.
