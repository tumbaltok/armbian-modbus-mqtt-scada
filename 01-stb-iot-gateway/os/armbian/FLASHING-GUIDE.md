# Panduan Flashing OS Armbian untuk STB FiberHome HG680P

Referensi utama GitHub:
- **Armbian Image Builder:** [ophub/amlogic-s9xxx-armbian](https://github.com/ophub/amlogic-s9xxx-armbian)
- **Komunitas B860H / HG680P:** [hafidhh/B860H-HG680P-Armbian](https://github.com/hafidhh/B860H-HG680P-Armbian)

---

## 1. Download Image Armbian S905X

Pilih image Armbian Debian (Bookworm/Trixie) atau Ubuntu (Jammy/Noble) untuk target **`s905x`** dari halaman Releases:
- `https://github.com/ophub/amlogic-s9xxx-armbian/releases`
- Contoh nama file: `Armbian_24.x.x_amlogic_s905x_bookworm_6.6.xx_server_xxxx.img.gz`

Atau jalankan script downloader otomatis (di Linux/WSL):
```bash
cd 01-stb-iot-gateway/os/armbian
chmod +x download-armbian.sh
./download-armbian.sh
```

## 2. Flash ke MicroSD / Flashdisk

1. Ekstrak file `.img.gz` / `.img.xz` menjadi `.img`.
2. Gunakan **BalenaEtcher**, **Rufus**, atau **USB Image Tool** untuk menulis file `.img` ke MicroSD (minimal 8 GB Class 10).

## 3. Atur DTB Khusus HG680P (Penting untuk Wi-Fi On!)

Setelah flashing, buka partisi `BOOT` pada MicroSD, lalu edit file `/uEnv.txt` atau `/extlinux/extlinux.conf`:
- Jika tersedia DTB khusus HG680P (disarankan untuk Wi-Fi RTL8189FS SDIO karena pin reset `0x55` berbeda):
  ```text
  FDT=/dtb/amlogic/meson-gxl-s905x-hg680p.dtb
  ```
- Jika belum ada `meson-gxl-s905x-hg680p.dtb` di image tersebut, gunakan sementara:
  ```text
  FDT=/dtb/amlogic/meson-gxl-s905x-p212.dtb
  ```
  *(Lihat contoh lengkap di `uEnv-hg680p.txt.example`).*

## 4. Booting Awal ke STB HG680P & Install ke eMMC (Opsional)

1. Masukkan MicroSD ke slot STB HG680P (jika STB masih Android, gunakan metode boot SD Card / *Update & Backup* / tusuk lubang reset sesuai firmware STB).
2. Login awal Armbian (default ophub biasanya `root` / `1234`), lalu selesaikan wizard pembuatan user/password dan timezone (`Asia/Jakarta`).
3. *(Sangat disarankan untuk ketahanan mati listrik)*: Jika sudah stabil di MicroSD, pindahkan OS ke internal **eMMC** STB dengan perintah bawaan ophub:
   ```bash
   armbian-install
   ```
   Pilih ID board untuk **HG680P / S905X-P212** (umumnya nomor **105** atau sesuai daftar yang tampil di layar) dan filesystem **ext4**.
4. Setelah reboot tanpa MicroSD, clone repository ini ke STB lalu jalankan `install-all.sh`.
