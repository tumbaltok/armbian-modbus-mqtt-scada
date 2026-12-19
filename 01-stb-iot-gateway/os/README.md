# OS & Driver Setup (STB HG680P - Armbian Amlogic S905X)

Folder ini memisahkan komponen **Sistem Operasi & Driver Hardware** dari aplikasi IoT Gateway (`tools/`):

1. **`armbian/`**:
   - Script download image Armbian terbaru untuk Amlogic S905X dari GitHub [`ophub/amlogic-s9xxx-armbian`](https://github.com/ophub/amlogic-s9xxx-armbian).
   - Panduan flashing ke MicroSD / eMMC dan pemilihan file DTB khusus HG680P (`meson-gxl-s905x-hg680p.dtb` / `meson-gxl-s905x-p212.dtb`).
2. **`wifi-rtl8189fs/`**:
   - Installer driver Wi-Fi internal STB HG680P (**Realtek RTL8189FS SDIO**) menggunakan repo komunitas GitHub ([`elsangithub/Driver_rtl8189fs_for_HG680P_Wifion`](https://github.com/elsangithub/Driver_rtl8189fs_for_HG680P_Wifion) & [`Ag2sap/HG680P-WiFi-Fix-Armbian-ARM64-RTL8189FS-Driver-Kernel-6.12`](https://github.com/Ag2sap/HG680P-WiFi-Fix-Armbian-ARM64-RTL8189FS-Driver-Kernel-6.12)).
   - Konfigurasi **NetworkManager (`nmcli`)** agar Wi-Fi otomatis tersambung saat boot dan menonaktifkan Wi-Fi power saving agar koneksi stabil 24/7.
3. **`usb-rs485/`**:
   - Aturan **udev** (`99-usb-rs485.rules`) agar USB-to-RS485 Converter (CH340/CH341, FT232, CP2102, PL2303) selalu dikenali sebagai **`/dev/ttyRS485`** (tidak berubah menjadi `/dev/ttyUSB0` atau `ttyUSB1` setelah restart/mati listrik).
   - Menghapus paket `brltty` yang sering membajak chip CH340 di Debian/Armbian.
