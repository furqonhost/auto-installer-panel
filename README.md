# 🦖 Pterodactyl Auto-Installer

Auto-installer untuk **Pterodactyl Panel** dan **Wings** di Ubuntu (20.04 / 22.04 / 24.04).

## ⚡ Quick Install

Jalankan di VPS Ubuntu kamu:

```bash
bash <(curl -s https://raw.githubusercontent.com/USERNAME/REPO/main/install.sh)
```

> **Ganti** `USERNAME/REPO` dengan username dan nama repository GitHub kamu.

## 📋 Fitur

| Menu | Deskripsi |
|------|-----------|
| **1. Instal Panel** | Install Pterodactyl Panel beserta semua dependensi (PHP, MariaDB, Nginx, Redis, Composer) |
| **2. Instal Wings** | Install Wings (Daemon) beserta Docker |
| **3. Instal Panel + Wings** | Install keduanya sekaligus dalam satu proses |
| **4. Uninstal** | Submenu untuk menghapus komponen |

### Submenu Uninstal

| Menu | Deskripsi |
|------|-----------|
| **1. Uninstal Panel** | Hapus Panel, database, dan konfigurasi Nginx |
| **2. Uninstal Wings** | Hapus Wings, konfigurasi, dan opsional hapus Docker |
| **3. Uninstal Semua** | Hapus semua komponen Pterodactyl |

## 🔐 Default Admin

| Field | Value |
|-------|-------|
| Username | `admin` |
| Password | `1` |

> ⚠️ **Segera ganti password setelah login!**

## 📦 Dependensi yang Diinstal

### Panel
- PHP 8.3 + Extensions
- MariaDB Server
- Nginx
- Redis
- Composer
- Certbot (SSL)

### Wings
- Docker
- Wings Binary

## 🔧 Cara Penggunaan

### 1. Siapkan VPS
- VPS dengan Ubuntu 20.04, 22.04, atau 24.04
- Minimal 2GB RAM (rekomendasi 4GB)
- Akses root

### 2. (Opsional) Siapkan Domain
- Arahkan domain/subdomain ke IP VPS
- Contoh: `panel.domain.com` → IP VPS
- Contoh: `node.domain.com` → IP VPS

### 3. Jalankan Installer

```bash
# Login sebagai root
sudo su

# Jalankan installer
bash <(curl -s https://raw.githubusercontent.com/USERNAME/REPO/main/install.sh)
```

### 4. Ikuti Menu Interaktif
- Pilih opsi yang diinginkan
- Masukkan alamat panel / wings saat diminta
- Tunggu proses instalasi selesai

### 5. Setup Wings (Setelah Panel Terinstal)
1. Login ke Panel → Admin → Nodes → Create New
2. Isi FQDN dengan alamat Wings
3. Setelah node dibuat, buka tab **Configuration**
4. Copy konfigurasi dan paste ke `/etc/pterodactyl/config.yml`
5. Start Wings: `sudo systemctl start wings`

## 📁 Lokasi File Penting

| File | Lokasi |
|------|--------|
| Panel | `/var/www/pterodactyl` |
| Panel .env | `/var/www/pterodactyl/.env` |
| Wings Config | `/etc/pterodactyl/config.yml` |
| Wings Binary | `/usr/local/bin/wings` |
| Nginx Config | `/etc/nginx/sites-available/pterodactyl.conf` |
| Queue Worker | `/etc/systemd/system/pteroq.service` |
| Wings Service | `/etc/systemd/system/wings.service` |

## 🛠️ Perintah Berguna

```bash
# Cek status panel queue
sudo systemctl status pteroq

# Cek status wings
sudo systemctl status wings

# Restart panel queue
sudo systemctl restart pteroq

# Restart wings
sudo systemctl restart wings

# Cek log wings
sudo journalctl -u wings -f

# Cek log nginx
sudo tail -f /var/log/nginx/pterodactyl.app-error.log
```

## ⚠️ Catatan Penting

1. Script ini **harus dijalankan sebagai root**
2. Pastikan port **80**, **443**, **8080**, dan **2022** terbuka di firewall
3. Password default `1` sangat lemah — **segera ganti** setelah instalasi
4. Untuk production, gunakan domain asli dengan SSL (Let's Encrypt)
5. Backup database secara berkala

## 📄 Lisensi

MIT License - Bebas digunakan dan dimodifikasi.
