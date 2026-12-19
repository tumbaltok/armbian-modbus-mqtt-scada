# Panduan Lengkap Step-by-Step: STB HG680P IoT Gateway & SCADA Server

Repositori: `https://github.com/tumbaltok/armbian-modbus-mqtt-scada`

Panduan ini membahas instalasi dari nol mulai dari perakitan kabel perangkat keras, persiapan VPN Tailscale, setup sisi Server, instalasi OS Armbian di STB HG680P (via Wi-Fi tanpa LAN), penyesuaian Node-RED Modbus, hingga pengujian **auto-run setelah listrik mati**.

---

## Tahap 1 — Perakitan Hardware & Wiring

Siapkan seluruh perangkat berikut:
1. **Power Supply 24V DC**
2. **Signal Generator 4–20mA / Pulse Generator**
3. **Modul Modbus RTU Analog Input 4–20mA**
4. **Kabel Twisted Pair & Kabel Jumper**
5. **USB to RS485 Converter (Linux compatible: CH340 / FT232 / CP2102)**
6. **STB FiberHome HG680P**

### Wiring Loop 24V DC + 4–20mA + RS485
```text
[Power Supply 24V DC]
   ├── (+24V) ──► (VCC) Modul Modbus RTU
   ├── (GND)  ──► (GND) Modul Modbus RTU
   └── (+24V) ──► (+) Signal Generator 4-20mA (-) ──► (AI1+) Modul Modbus RTU (AI1-) ──► (GND PSU)

[Modul Modbus RTU]                         [USB-to-RS485 Converter]
   ├── Terminal A+  ═════ Twisted Pair ═════► Terminal A+ / D+
   └── Terminal B-  ═════ Twisted Pair ═════► Terminal B- / D-
                                                    │
                                              Colok ke Port USB
                                             [STB HG680P Armbian]
```

> [!WARNING]
> Pastikan catu daya 24V DC tidak terbalik polaritasnya, dan pastikan jalur RS485 **A+ bertemu A+** serta **B- bertemu B-**. Jika terbalik, komunikasi Modbus akan timeout (`RS485 read timeout`), namun tidak merusak hardware.

---

## Tahap 2 — Membuat Tailscale Auth Key (VPN)

Karena STB terhubung menggunakan **Wi-Fi** (bisa berbeda jaringan/lokasi dengan Server), keduanya dihubungkan via mesh VPN **Tailscale**:
1. Buka https://login.tailscale.com dan login.
2. Masuk ke **Settings** → **Keys** → klik **Generate auth key**.
3. Centang opsi **Reusable** (agar bisa dipakai untuk Server dan STB) dan **Pre-authorized** (jika ada), lalu salin key (`tskey-auth-...`).

---

## Tahap 3 — Setup Sisi Server (`02-scada-server`)

Jalankan langkah ini di komputer/VPS/Mini-PC **Server** (Ubuntu/Debian Linux):

### 3.1 Clone Repo & Isi Konfigurasi
```bash
git clone https://github.com/tumbaltok/armbian-modbus-mqtt-scada.git
cd armbian-modbus-mqtt-scada/02-scada-server
cp .env.example .env
nano .env
```
Isi variabel penting di `.env`:
- `TAILSCALE_AUTHKEY=tskey-auth-xxxxx`
- `POSTGRES_PASSWORD=` (ubah sesuai keinginan)
- `GF_SECURITY_ADMIN_PASSWORD=` (password login Grafana)

### 3.2 Jalankan Installer Server
```bash
chmod +x install-server.sh
sudo ./install-server.sh
```
Script ini akan otomatis menginstall **Docker**, **Tailscale**, dan menjalankan 5 container (`scada-emqx`, `scada-timescaledb`, `scada-backend-api`, `scada-grafana`, `scada-web-ui`) dengan policy `restart: unless-stopped`.

### 3.3 Catat IP Tailscale Server & Cek Dashboard
```bash
tailscale ip -4
# Contoh output: 100.64.0.10  <-- CATAT IP INI untuk konfigurasi STB!
```
Buka browser dan pastikan layanan berjalan:
- **SCADA Web UI/UX:** `http://localhost:8080` (klik tombol **+ Simulasi 4–20mA** untuk menguji alur Backend → TimescaleDB → WebSocket → Grafik)
- **Grafana:** `http://localhost:3000` (user: `admin`, password sesuai `.env`) → buka menu **Dashboards → SCADA IIoT → SCADA STB HG680P - Monitoring 4-20mA & Pulse**
- **EMQX Dashboard:** `http://localhost:18083` (`admin` / `public`)
- **REST API Docs:** `http://localhost:8000/docs`

---

## Tahap 4 — Install Armbian OS di STB HG680P (`os/armbian`)

### 4.1 Download & Flash Image Armbian S905X
1. Unduh image Armbian untuk **Amlogic S905X** (Debian Bookworm server) dari GitHub [`ophub/amlogic-s9xxx-armbian`](https://github.com/ophub/amlogic-s9xxx-armbian/releases), atau jalankan `01-stb-iot-gateway/os/armbian/download-armbian.sh` di Linux/WSL.
2. Ekstrak `.img.gz` / `.img.xz` menjadi `.img`.
3. Flash ke **MicroSD** (minimal 8 GB Class 10) menggunakan BalenaEtcher atau Rufus.

### 4.2 Atur DTB HG680P (Kunci agar Wi-Fi Menyala)
Buka partisi `BOOT` di MicroSD, lalu edit file `uEnv.txt` (atau `extlinux/extlinux.conf`) agar baris `FDT` mengarah ke DTB HG680P:
```text
FDT=/dtb/amlogic/meson-gxl-s905x-hg680p.dtb
```
*(Jika file tersebut belum tersedia di image yang diunduh, gunakan `FDT=/dtb/amlogic/meson-gxl-s905x-p212.dtb`, lihat contoh di `01-stb-iot-gateway/os/armbian/uEnv-hg680p.txt.example`).*

### 4.3 Boot Awal & Pindah ke eMMC Internal (Disarankan)
1. Masukkan MicroSD ke STB HG680P, nyalakan STB.
2. Login via SSH/HDMI (`root` / `1234` default ophub), selesaikan wizard pembuatan password dan timezone (`Asia/Jakarta`).
3. Pindahkan OS ke eMMC internal agar lebih tahan saat listrik sering mati:
   ```bash
   armbian-install
   ```
   Pilih nomor board untuk **HG680P / S905X-P212** (umumnya `105`) dan pilih filesystem `ext4`. Setelah selesai, cabut MicroSD lalu reboot.

---

## Tahap 5 — Instalasi Otomatis IoT Gateway di STB HG680P (`01-stb-iot-gateway`)

> [!TIP]
> Saat STB baru pertama kali boot dan Wi-Fi belum dikonfigurasi, Anda bisa menggunakan tethering USB dari HP atau kabel LAN sementara **khusus saat instalasi**. Setelah `install-all.sh` selesai, cabut kabel LAN/HP dan STB akan berjalan penuh menggunakan **Wi-Fi**.

### 5.1 Clone Repo & Isi `.env` di STB
```bash
sudo apt-get update && sudo apt-get install -y git
git clone https://github.com/tumbaltok/armbian-modbus-mqtt-scada.git
cd armbian-modbus-mqtt-scada/01-stb-iot-gateway
cp .env.example .env
nano .env
```
Isi parameter berikut pada `.env`:
```env
GATEWAY_ID=stb-hg680p-01
GATEWAY_USER=root

WIFI_SSID=NamaWiFiAnda
WIFI_PASSWORD=PasswordWiFiAnda
WIFI_INTERFACE=wlan0

TAILSCALE_AUTHKEY=tskey-auth-xxxxx
TAILSCALE_HOSTNAME=stb-hg680p-gateway-01

MQTT_BROKER_HOST=100.64.0.10    # <-- IP Tailscale Server dari Tahap 3.3
MQTT_BROKER_PORT=1883
MQTT_TOPIC_PREFIX=scada

RS485_DEVICE=/dev/ttyRS485
MODBUS_BAUDRATE=9600
MODBUS_SLAVE_ID=1
```

### 5.2 Jalankan Master Installer
```bash
sudo ./install-all.sh
```
Script ini secara otomatis melakukan 5 tahap berurutan:
1. Memasang driver Wi-Fi internal **RTL8189FS** (`os/wifi-rtl8189fs/install-wifi-driver.sh`).
2. Mengatur **NetworkManager** agar Wi-Fi otomatis konek saat boot dan mematikan Wi-Fi power saving (`os/wifi-rtl8189fs/configure-wifi.sh`).
3. Menghapus `brltty` & memasang udev rule sehingga USB-to-RS485 selalu terbaca di `/dev/ttyRS485` (`os/usb-rs485/setup-rs485.sh`).
4. Menginstall **Tailscale VPN** & **Node-RED + `node-red-contrib-modbus`**, lalu menyalin `flows.json` dan `settings.js`.
5. Mengaktifkan **Auto-Run Systemd** (`nodered.service`, `tailscaled`, `wifi-watchdog.timer`, serta hardware watchdog jika tersedia).

---

## Tahap 6 — Penyesuaian Node-RED & Verifikasi Pembacaan Sensor

1. Cabut kabel LAN (jika sebelumnya dipakai), reboot STB:
   ```bash
   sudo reboot
   ```
2. Setelah STB menyala kembali, cek apakah Wi-Fi, Tailscale, dan RS485 aktif:
   ```bash
   ip a show wlan0
   tailscale status
   ls -l /dev/ttyRS485
   ```
3. Buka editor Node-RED STB dari browser (pakai IP Wi-Fi atau IP Tailscale STB):
   `http://<IP_STB>:1880`
4. Di tab **Modbus RTU -> MQTT Gateway**:
   - **Uji tanpa sensor dulu:** klik tombol inject pada node **`Simulasi Uji MQTT (Klik Manual)`**. Pastikan data langsung muncul di **Web UI Server (`:8080`)** dan **Grafana (`:3000`)**.
   - **Penyesuaian modul Modbus fisik:** buka node function **`Request Holding/Input Reg (4 Reg)`**:
     - Ubah `fc: 4` (Input Register) menjadi `fc: 3` (Holding Register) jika modul Modbus Anda memakai Holding Register.
     - Sesuaikan `address` awal dan `quantity` register dengan datasheet modul Modbus Analog Input 4–20mA Anda.
     - Sesuaikan `RAW_MIN` / `RAW_MAX` di `/etc/stb-gateway.env` (misal `4000..20000` untuk modul pembacaan uA, atau `0..4095` untuk ADC 12-bit), lalu restart Node-RED: `sudo systemctl restart nodered`.

---

## Tahap 7 — Uji Ketahanan Mati Listrik (Auto-Run)

Untuk memastikan gateway pulih otomatis tanpa disentuh saat listrik padam:
1. Cabut kabel power STB HG680P (simulasi mati listrik).
2. Matikan dan nyalakan ulang router Wi-Fi Anda (simulasi router ikut reboot lebih lambat dari STB).
3. Pasang kembali kabel power STB, tunggu sekitar **60–90 detik**.
4. Cek bahwa seluruh layanan hidup kembali secara otomatis:
   - Di **Web UI Server (`http://<IP_SERVER>:8080`)**: status gateway otomatis menjadi `ONLINE` dan grafik arus 4–20mA kembali bergerak.
   - Jika dicek lewat SSH ke STB:
     ```bash
     systemctl is-active NetworkManager tailscaled nodered
     systemctl list-timers wifi-watchdog.timer --no-pager
     ```

---

## Tahap 8 — Troubleshooting Cepat

| Masalah | Penyebab Umum | Solusi |
|--------|---------------|--------|
| `wlan0` tidak muncul di STB | DTB salah atau kernel header belum ada saat build driver `8189fs` | Pastikan `FDT=/dtb/amlogic/meson-gxl-s905x-hg680p.dtb` di `/boot/uEnv.txt`, cek `lsmod \| grep 8189fs`, jalankan ulang `sudo ./os/wifi-rtl8189fs/install-wifi-driver.sh` |
| `/dev/ttyRS485` tidak muncul | Paket `brltty` masih aktif atau chip USB tidak masuk daftar VID/PID | Cek `lsusb` dan `dmesg \| grep tty`, pastikan `sudo apt remove -y brltty`, lalu tambahkan `idVendor`/`idProduct` ke `/etc/udev/rules.d/99-usb-rs485.rules` |
| Node-RED error `Modbus timeout` | Kabel `A+`/`B-` terbalik, baudrate salah, atau `fc: 3` vs `fc: 4` salah | Tukar kabel RS485 `A+`/`B-`, cek baudrate (`9600`), Slave ID, dan register di datasheet modul |
| Data tidak masuk ke Server | Salah `MQTT_BROKER_HOST` atau Tailscale belum terkoneksi | Cek `tailscale ping <IP_TAILSCALE_SERVER>` dari STB dan cek `docker ps` di Server |
