# Tools IoT Gateway (STB HG680P)

Folder ini memisahkan aplikasi & service **IoT Gateway** dari komponen OS/Driver (`../os/`):

1. **`tailscale/`** — VPN Mesh terenkripsi menggunakan installer resmi [`tailscale/tailscale`](https://github.com/tailscale/tailscale) sehingga STB dapat mengirim MQTT ke Server dengan aman melalui Wi-Fi dari jaringan mana pun.
2. **`node-red/`** — Engine IoT Gateway berbasis [`node-red/linux-installers`](https://github.com/node-red/linux-installers) dan [`BiancoRoyal/node-red-contrib-modbus`](https://github.com/BiancoRoyal/node-red-contrib-modbus), lengkap dengan `flows.json` siap pakai untuk membaca **Modbus RTU 4–20mA & Pulse** lalu mengirim ke **EMQX MQTT Broker**.
3. **`auto-run/`** — Konfigurasi **Systemd**, **Wi-Fi & Tailscale Watchdog**, serta **Hardware Watchdog** agar seluruh layanan otomatis menyala dan pulih sendiri setelah listrik padam (*power-loss auto-recovery*).
