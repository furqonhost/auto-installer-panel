#!/bin/bash

########################################################################
#                                                                      #
#   Pterodactyl Auto-Installer                                         #
#   Compatible with: Ubuntu 20.04 / 22.04 / 24.04                     #
#   Default Admin: admin / password: 1                                 #
#                                                                      #
#   Usage:                                                             #
#   bash <(curl -s https://raw.githubusercontent.com/furqonhost/auto-installer-panel/main/install.sh)
#                                                                      #
#                                                                      #
########################################################################

set -e

# ========================== WARNA ==========================
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
WHITE='\033[1;37m'
NC='\033[0m' # No Color
BOLD='\033[1m'
DIM='\033[2m'

# ========================== VARIABEL ==========================
PANEL_DIR="/var/www/pterodactyl"
WINGS_DIR="/etc/pterodactyl"
WINGS_BIN="/usr/local/bin/wings"
DB_NAME="panel"
DB_USER="pterodactyl"
DB_PASS=$(openssl rand -base64 16 2>/dev/null || cat /dev/urandom | tr -dc 'a-zA-Z0-9' | head -c 16)
FQDN_PANEL=""
FQDN_WINGS=""
PHP_VERSION="8.3"

# ========================== FUNGSI UTILITAS ==========================

print_banner() {
    clear
    echo -e "${CYAN}"
    echo "╔══════════════════════════════════════════════════════════════════╗"
    echo "║                                                                ║"
    echo "║   ██████╗ ████████╗███████╗██████╗  ██████╗                    ║"
    echo "║   ██╔══██╗╚══██╔══╝██╔════╝██╔══██╗██╔═══██╗                  ║"
    echo "║   ██████╔╝   ██║   █████╗  ██████╔╝██║   ██║                  ║"
    echo "║   ██╔═══╝    ██║   ██╔══╝  ██╔══██╗██║   ██║                  ║"
    echo "║   ██║        ██║   ███████╗██║  ██║╚██████╔╝                  ║"
    echo "║   ╚═╝        ╚═╝   ╚══════╝╚═╝  ╚═╝ ╚═════╝                  ║"
    echo "║                                                                ║"
    echo "║          Pterodactyl Auto-Installer for Ubuntu                  ║"
    echo "║                                                                ║"
    echo "╚══════════════════════════════════════════════════════════════════╝"
    echo -e "${NC}"
}

print_separator() {
    echo -e "${DIM}──────────────────────────────────────────────────────────────────${NC}"
}

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[✔]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[⚠]${NC} $1"
}

log_error() {
    echo -e "${RED}[✘]${NC} $1"
}

log_step() {
    echo -e "\n${MAGENTA}▸${NC} ${BOLD}$1${NC}"
}

confirm_action() {
    local message="$1"
    echo -e -n "${YELLOW}${message} (y/n): ${NC}"
    read -r confirm
    if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
        log_warn "Dibatalkan oleh user."
        return 1
    fi
    return 0
}

check_root() {
    if [[ $EUID -ne 0 ]]; then
        log_error "Script ini harus dijalankan sebagai root!"
        log_info "Jalankan: sudo bash install.sh"
        exit 1
    fi
}

check_os() {
    if ! grep -qi "ubuntu" /etc/os-release 2>/dev/null; then
        log_error "Script ini hanya mendukung Ubuntu!"
        exit 1
    fi

    OS_VERSION=$(grep VERSION_ID /etc/os-release | cut -d '"' -f 2)
    log_info "Terdeteksi Ubuntu ${OS_VERSION}"

    case "$OS_VERSION" in
        20.04|22.04|24.04)
            log_success "Versi Ubuntu didukung."
            ;;
        *)
            log_warn "Versi Ubuntu ${OS_VERSION} belum diuji. Melanjutkan..."
            ;;
    esac
}

check_existing_panel() {
    if [[ -d "$PANEL_DIR" ]]; then
        log_warn "Panel Pterodactyl sudah terinstal di ${PANEL_DIR}"
        if ! confirm_action "Apakah Anda ingin menimpa instalasi yang ada?"; then
            exit 0
        fi
    fi
}

check_existing_wings() {
    if [[ -f "$WINGS_BIN" ]]; then
        log_warn "Wings sudah terinstal."
        if ! confirm_action "Apakah Anda ingin menimpa instalasi yang ada?"; then
            exit 0
        fi
    fi
}

get_panel_fqdn() {
    echo ""
    echo -e "${WHITE}Masukkan domain/alamat untuk Panel${NC}"
    echo -e "${DIM}Contoh: panel.domain.com atau IP address${NC}"
    echo -e -n "${CYAN}➜ Alamat Panel: ${NC}"
    read -r FQDN_PANEL

    if [[ -z "$FQDN_PANEL" ]]; then
        log_error "Alamat panel tidak boleh kosong!"
        get_panel_fqdn
    fi
}

get_wings_fqdn() {
    echo ""
    echo -e "${WHITE}Masukkan domain/alamat untuk Wings (Node)${NC}"
    echo -e "${DIM}Contoh: node.domain.com atau IP address${NC}"
    echo -e -n "${CYAN}➜ Alamat Wings: ${NC}"
    read -r FQDN_WINGS

    if [[ -z "$FQDN_WINGS" ]]; then
        log_error "Alamat wings tidak boleh kosong!"
        get_wings_fqdn
    fi
}

detect_ip() {
    SERVER_IP=$(hostname -I | awk '{print $1}')
    if [[ -z "$SERVER_IP" ]]; then
        SERVER_IP=$(curl -s4 ifconfig.me 2>/dev/null || echo "UNKNOWN")
    fi
}

is_valid_domain() {
    local domain="$1"
    # Cek apakah bukan IP address
    if [[ "$domain" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        return 1 # IP address, bukan domain
    fi
    return 0 # Domain valid
}

# ========================== INSTAL DEPENDENSI ==========================

install_dependencies() {
    log_step "Menginstal dependensi dasar..."

    apt update -y && apt upgrade -y
    apt install -y \
        software-properties-common \
        curl \
        apt-transport-https \
        ca-certificates \
        gnupg \
        lsb-release \
        wget \
        tar \
        unzip \
        git \
        cron

    log_success "Dependensi dasar terinstal."
}

install_php() {
    log_step "Menginstal PHP ${PHP_VERSION}..."

    # Tambah repository PHP
    add-apt-repository -y ppa:ondrej/php
    apt update -y

    apt install -y \
        "php${PHP_VERSION}" \
        "php${PHP_VERSION}-common" \
        "php${PHP_VERSION}-cli" \
        "php${PHP_VERSION}-gd" \
        "php${PHP_VERSION}-mysql" \
        "php${PHP_VERSION}-mbstring" \
        "php${PHP_VERSION}-bcmath" \
        "php${PHP_VERSION}-xml" \
        "php${PHP_VERSION}-fpm" \
        "php${PHP_VERSION}-curl" \
        "php${PHP_VERSION}-zip" \
        "php${PHP_VERSION}-intl" \
        "php${PHP_VERSION}-sqlite3" \
        "php${PHP_VERSION}-tokenizer"

    # Konfigurasi PHP
    sed -i "s/upload_max_filesize = .*/upload_max_filesize = 100M/" "/etc/php/${PHP_VERSION}/fpm/php.ini"
    sed -i "s/post_max_size = .*/post_max_size = 100M/" "/etc/php/${PHP_VERSION}/fpm/php.ini"

    systemctl enable "php${PHP_VERSION}-fpm"
    systemctl restart "php${PHP_VERSION}-fpm"

    log_success "PHP ${PHP_VERSION} terinstal."
}

install_composer() {
    log_step "Menginstal Composer..."

    curl -sS https://getcomposer.org/installer | php -- --install-dir=/usr/local/bin --filename=composer

    log_success "Composer terinstal."
}

install_mariadb() {
    log_step "Menginstal MariaDB..."

    apt install -y mariadb-server mariadb-client

    systemctl enable mariadb
    systemctl start mariadb

    # Buat database dan user
    log_info "Membuat database dan user..."

    mysql -u root -e "CREATE DATABASE IF NOT EXISTS ${DB_NAME};"
    mysql -u root -e "CREATE USER IF NOT EXISTS '${DB_USER}'@'127.0.0.1' IDENTIFIED BY '${DB_PASS}';"
    mysql -u root -e "GRANT ALL PRIVILEGES ON ${DB_NAME}.* TO '${DB_USER}'@'127.0.0.1' WITH GRANT OPTION;"
    mysql -u root -e "FLUSH PRIVILEGES;"

    log_success "MariaDB terinstal dan database '${DB_NAME}' telah dibuat."
}

install_redis() {
    log_step "Menginstal Redis..."

    apt install -y redis-server

    systemctl enable redis-server
    systemctl start redis-server

    log_success "Redis terinstal."
}

install_nginx() {
    log_step "Menginstal Nginx..."

    apt install -y nginx

    systemctl enable nginx

    log_success "Nginx terinstal."
}

install_certbot() {
    log_step "Menginstal Certbot..."

    apt install -y certbot python3-certbot-nginx

    log_success "Certbot terinstal."
}

# ========================== INSTAL PANEL ==========================

install_panel() {
    print_banner
    echo -e "${GREEN}${BOLD}  ▸ Instalasi Panel Pterodactyl${NC}\n"
    print_separator

    check_existing_panel
    get_panel_fqdn
    detect_ip

    echo ""
    print_separator
    echo -e "${WHITE}Konfigurasi Instalasi Panel:${NC}"
    echo -e "  Domain Panel  : ${CYAN}${FQDN_PANEL}${NC}"
    echo -e "  IP Server     : ${CYAN}${SERVER_IP}${NC}"
    echo -e "  Database      : ${CYAN}${DB_NAME}${NC}"
    echo -e "  DB User       : ${CYAN}${DB_USER}${NC}"
    echo -e "  Admin User    : ${CYAN}admin${NC}"
    echo -e "  Admin Pass    : ${CYAN}1${NC}"
    print_separator
    echo ""

    if ! confirm_action "Lanjutkan instalasi Panel?"; then
        return
    fi

    echo ""
    log_step "Memulai instalasi Panel Pterodactyl..."

    # Instal semua dependensi
    install_dependencies
    install_php
    install_composer
    install_mariadb
    install_redis
    install_nginx
    install_certbot

    # Download panel
    log_step "Mendownload Panel Pterodactyl..."

    mkdir -p "$PANEL_DIR"
    cd "$PANEL_DIR"

    curl -Lo panel.tar.gz https://github.com/pterodactyl/panel/releases/latest/download/panel.tar.gz
    tar -xzvf panel.tar.gz
    rm -f panel.tar.gz
    chmod -R 755 storage/* bootstrap/cache/

    log_success "Panel berhasil didownload."

    # Setup environment
    log_step "Mengkonfigurasi environment..."

    cp .env.example .env

    # Install composer dependencies
    COMPOSER_ALLOW_SUPERUSER=1 composer install --no-dev --optimize-autoloader --no-interaction

    # Generate key
    php artisan key:generate --force

    # Konfigurasi environment
    log_step "Mengkonfigurasi aplikasi..."

    php artisan p:environment:setup \
        --author="admin@${FQDN_PANEL}" \
        --url="http://${FQDN_PANEL}" \
        --timezone="Asia/Jakarta" \
        --cache="redis" \
        --session="redis" \
        --queue="redis" \
        --redis-host="127.0.0.1" \
        --redis-pass="" \
        --redis-port="6379" \
        --settings-ui=true \
        --telemetry=false \
        --no-interaction

    php artisan p:environment:database \
        --host="127.0.0.1" \
        --port="3306" \
        --database="${DB_NAME}" \
        --username="${DB_USER}" \
        --password="${DB_PASS}" \
        --no-interaction

    # Migrasi database
    log_step "Menjalankan migrasi database..."

    php artisan migrate --seed --force

    # Buat admin user default
    log_step "Membuat user admin default..."

    php artisan p:user:make \
        --email="admin@${FQDN_PANEL}" \
        --username="admin" \
        --name-first="Admin" \
        --name-last="User" \
        --password="1" \
        --admin=1 \
        --no-interaction

    log_success "User admin berhasil dibuat (username: admin, password: 1)"

    # Set permission
    log_step "Mengatur permission file..."

    chown -R www-data:www-data "$PANEL_DIR"/*

    # Konfigurasi crontab
    log_step "Mengkonfigurasi cron job..."

    (crontab -l 2>/dev/null; echo "* * * * * php ${PANEL_DIR}/artisan schedule:run >> /dev/null 2>&1") | sort -u | crontab -

    # Konfigurasi queue worker (systemd)
    log_step "Mengkonfigurasi queue worker..."

    cat > /etc/systemd/system/pteroq.service <<EOF
# Pterodactyl Queue Worker File
[Unit]
Description=Pterodactyl Queue Worker
After=redis-server.service

[Service]
User=www-data
Group=www-data
Restart=always
ExecStart=/usr/bin/php ${PANEL_DIR}/artisan queue:work --queue=high,standard,low --sleep=3 --tries=3
StartLimitInterval=180
StartLimitBurst=30
RestartSec=5s

[Install]
WantedBy=multi-user.target
EOF

    systemctl enable pteroq
    systemctl start pteroq

    log_success "Queue worker terinstal."

    # Konfigurasi Nginx
    configure_nginx_panel

    echo ""
    print_separator
    echo -e "${GREEN}${BOLD}  ✔ Panel Pterodactyl berhasil diinstal!${NC}"
    print_separator
    echo ""
    echo -e "  ${WHITE}Akses Panel    :${NC} ${CYAN}http://${FQDN_PANEL}${NC}"
    echo -e "  ${WHITE}Username       :${NC} ${CYAN}admin${NC}"
    echo -e "  ${WHITE}Password       :${NC} ${CYAN}1${NC}"
    echo -e "  ${WHITE}Database       :${NC} ${CYAN}${DB_NAME}${NC}"
    echo -e "  ${WHITE}DB User        :${NC} ${CYAN}${DB_USER}${NC}"
    echo -e "  ${WHITE}DB Password    :${NC} ${CYAN}${DB_PASS}${NC}"
    echo ""
    echo -e "  ${YELLOW}⚠ Segera ganti password admin setelah login!${NC}"
    echo ""
    print_separator

    # Coba setup SSL jika domain valid
    if is_valid_domain "$FQDN_PANEL"; then
        echo ""
        if confirm_action "Apakah Anda ingin menginstal SSL (Let's Encrypt)?"; then
            setup_ssl_panel
        fi
    fi
}

configure_nginx_panel() {
    log_step "Mengkonfigurasi Nginx untuk Panel..."

    # Hapus default config
    rm -f /etc/nginx/sites-enabled/default

    cat > /etc/nginx/sites-available/pterodactyl.conf <<EOF
server {
    listen 80;
    server_name ${FQDN_PANEL};

    root ${PANEL_DIR}/public;
    index index.html index.htm index.php;
    charset utf-8;

    location / {
        try_files \$uri \$uri/ /index.php?\$query_string;
    }

    location = /favicon.ico { access_log off; log_not_found off; }
    location = /robots.txt  { access_log off; log_not_found off; }

    access_log off;
    error_log  /var/log/nginx/pterodactyl.app-error.log error;

    # allow larger file uploads and longer script runtimes
    client_max_body_size 100m;
    client_body_timeout 120s;

    sendfile off;

    location ~ \.php$ {
        fastcgi_split_path_info ^(.+\.php)(/.+)$;
        fastcgi_pass unix:/run/php/php${PHP_VERSION}-fpm.sock;
        fastcgi_index index.php;
        include fastcgi_params;
        fastcgi_param PHP_VALUE "upload_max_filesize = 100M \n post_max_size=100M";
        fastcgi_param SCRIPT_FILENAME \$document_root\$fastcgi_script_name;
        fastcgi_param HTTP_PROXY "";
        fastcgi_intercept_errors off;
        fastcgi_buffer_size 16k;
        fastcgi_buffers 4 16k;
        fastcgi_connect_timeout 300;
        fastcgi_send_timeout 300;
        fastcgi_read_timeout 300;
    }

    location ~ /\.ht {
        deny all;
    }
}
EOF

    ln -sf /etc/nginx/sites-available/pterodactyl.conf /etc/nginx/sites-enabled/pterodactyl.conf

    # Test konfigurasi
    nginx -t

    systemctl restart nginx

    log_success "Nginx Panel terkonfigurasi."
}

setup_ssl_panel() {
    log_step "Menginstal SSL untuk Panel..."

    certbot --nginx -d "${FQDN_PANEL}" --non-interactive --agree-tos --email "admin@${FQDN_PANEL}" --redirect

    if [[ $? -eq 0 ]]; then
        # Update URL di .env
        sed -i "s|APP_URL=http://|APP_URL=https://|g" "${PANEL_DIR}/.env"
        php -r "opcache_reset();" 2>/dev/null || true
        log_success "SSL berhasil diinstal untuk Panel."
    else
        log_warn "Gagal menginstal SSL. Panel tetap berjalan di HTTP."
    fi
}

# ========================== INSTAL WINGS ==========================

install_wings() {
    print_banner
    echo -e "${GREEN}${BOLD}  ▸ Instalasi Wings (Daemon)${NC}\n"
    print_separator

    check_existing_wings
    get_wings_fqdn
    detect_ip

    echo ""
    print_separator
    echo -e "${WHITE}Konfigurasi Instalasi Wings:${NC}"
    echo -e "  Domain Wings  : ${CYAN}${FQDN_WINGS}${NC}"
    echo -e "  IP Server     : ${CYAN}${SERVER_IP}${NC}"
    print_separator
    echo ""

    if ! confirm_action "Lanjutkan instalasi Wings?"; then
        return
    fi

    echo ""
    log_step "Memulai instalasi Wings..."

    # Update sistem
    apt update -y && apt upgrade -y

    # Instal dependensi dasar
    apt install -y \
        curl \
        ca-certificates \
        gnupg \
        lsb-release \
        certbot

    # Instal Docker
    install_docker

    # Download Wings
    log_step "Mendownload Wings..."

    mkdir -p /etc/pterodactyl
    
    # Deteksi arsitektur
    ARCH=$(uname -m)
    case "$ARCH" in
        x86_64|amd64)
            WINGS_ARCH="amd64"
            ;;
        aarch64|arm64)
            WINGS_ARCH="arm64"
            ;;
        *)
            log_error "Arsitektur ${ARCH} tidak didukung!"
            exit 1
            ;;
    esac

    curl -L -o /usr/local/bin/wings \
        "https://github.com/pterodactyl/wings/releases/latest/download/wings_linux_${WINGS_ARCH}"

    chmod u+x /usr/local/bin/wings

    log_success "Wings berhasil didownload."

    # Buat systemd service
    log_step "Mengkonfigurasi Wings service..."

    cat > /etc/systemd/system/wings.service <<EOF
[Unit]
Description=Pterodactyl Wings Daemon
After=docker.service
Requires=docker.service
PartOf=docker.service

[Service]
User=root
WorkingDirectory=/etc/pterodactyl
LimitNOFILE=4096
PIDFile=/var/run/wings/daemon.pid
ExecStart=/usr/local/bin/wings
Restart=on-failure
StartLimitInterval=180
StartLimitBurst=30
RestartSec=5s

[Install]
WantedBy=multi-user.target
EOF

    systemctl enable wings

    echo ""
    print_separator
    echo -e "${GREEN}${BOLD}  ✔ Wings berhasil diinstal!${NC}"
    print_separator
    echo ""
    echo -e "  ${WHITE}Langkah selanjutnya:${NC}"
    echo ""
    echo -e "  ${CYAN}1.${NC} Login ke Panel Pterodactyl"
    echo -e "  ${CYAN}2.${NC} Buka menu ${WHITE}Admin → Nodes → Create New${NC}"
    echo -e "  ${CYAN}3.${NC} Isi FQDN dengan: ${CYAN}${FQDN_WINGS}${NC}"
    echo -e "  ${CYAN}4.${NC} Setelah node dibuat, buka tab ${WHITE}Configuration${NC}"
    echo -e "  ${CYAN}5.${NC} Copy konfigurasi dan paste ke:"
    echo -e "       ${YELLOW}/etc/pterodactyl/config.yml${NC}"
    echo -e "  ${CYAN}6.${NC} Jalankan Wings:"
    echo -e "       ${YELLOW}sudo systemctl start wings${NC}"
    echo ""
    print_separator

    # Setup SSL jika domain valid
    if is_valid_domain "$FQDN_WINGS"; then
        echo ""
        if confirm_action "Apakah Anda ingin menginstal SSL untuk Wings?"; then
            setup_ssl_wings
        fi
    fi
}

install_docker() {
    log_step "Menginstal Docker..."

    # Cek apakah Docker sudah terinstal
    if command -v docker &>/dev/null; then
        log_info "Docker sudah terinstal: $(docker --version)"
        return
    fi

    # Install Docker menggunakan script resmi
    curl -sSL https://get.docker.com/ | CHANNEL=stable bash

    systemctl enable docker
    systemctl start docker

    # Aktifkan swap accounting (untuk resource limits)
    log_info "Mengaktifkan swap accounting..."

    if grep -q "swapaccount" /etc/default/grub 2>/dev/null; then
        log_info "Swap accounting sudah dikonfigurasi."
    else
        GRUB_FILE="/etc/default/grub"
        if [[ -f "$GRUB_FILE" ]]; then
            sed -i 's/GRUB_CMDLINE_LINUX_DEFAULT="/GRUB_CMDLINE_LINUX_DEFAULT="swapaccount=1 /' "$GRUB_FILE"
            update-grub 2>/dev/null || true
            log_warn "Swap accounting dikonfigurasi. Reboot diperlukan untuk mengaktifkan."
        fi
    fi

    log_success "Docker terinstal: $(docker --version)"
}

setup_ssl_wings() {
    log_step "Menginstal SSL untuk Wings..."

    systemctl stop nginx 2>/dev/null || true

    certbot certonly --standalone -d "${FQDN_WINGS}" --non-interactive --agree-tos --email "admin@${FQDN_WINGS}"

    if [[ $? -eq 0 ]]; then
        log_success "SSL berhasil diinstal untuk Wings."
        echo -e "  ${WHITE}Sertifikat SSL:${NC}"
        echo -e "    Cert: ${CYAN}/etc/letsencrypt/live/${FQDN_WINGS}/fullchain.pem${NC}"
        echo -e "    Key:  ${CYAN}/etc/letsencrypt/live/${FQDN_WINGS}/privkey.pem${NC}"
    else
        log_warn "Gagal menginstal SSL untuk Wings."
    fi

    systemctl start nginx 2>/dev/null || true
}

# ========================== INSTAL PANEL + WINGS ==========================

install_both() {
    print_banner
    echo -e "${GREEN}${BOLD}  ▸ Instalasi Panel + Wings${NC}\n"
    print_separator

    get_panel_fqdn
    get_wings_fqdn
    detect_ip

    echo ""
    print_separator
    echo -e "${WHITE}Konfigurasi Instalasi:${NC}"
    echo -e "  Domain Panel  : ${CYAN}${FQDN_PANEL}${NC}"
    echo -e "  Domain Wings  : ${CYAN}${FQDN_WINGS}${NC}"
    echo -e "  IP Server     : ${CYAN}${SERVER_IP}${NC}"
    echo -e "  Admin User    : ${CYAN}admin${NC}"
    echo -e "  Admin Pass    : ${CYAN}1${NC}"
    print_separator
    echo ""

    if ! confirm_action "Lanjutkan instalasi Panel + Wings?"; then
        return
    fi

    # Instal Panel
    echo ""
    log_step "═══ FASE 1: Instalasi Panel ═══"
    install_panel_silent

    # Instal Wings
    echo ""
    log_step "═══ FASE 2: Instalasi Wings ═══"
    install_wings_silent

    echo ""
    print_separator
    echo -e "${GREEN}${BOLD}  ✔ Panel + Wings berhasil diinstal!${NC}"
    print_separator
    echo ""
    echo -e "  ${WHITE}═══ Panel ═══${NC}"
    echo -e "  Akses Panel    : ${CYAN}http://${FQDN_PANEL}${NC}"
    echo -e "  Username       : ${CYAN}admin${NC}"
    echo -e "  Password       : ${CYAN}1${NC}"
    echo -e "  DB Password    : ${CYAN}${DB_PASS}${NC}"
    echo ""
    echo -e "  ${WHITE}═══ Wings ═══${NC}"
    echo -e "  Domain Wings   : ${CYAN}${FQDN_WINGS}${NC}"
    echo ""
    echo -e "  ${WHITE}Langkah selanjutnya:${NC}"
    echo -e "  ${CYAN}1.${NC} Login ke Panel → Admin → Nodes → Create New"
    echo -e "  ${CYAN}2.${NC} Isi FQDN: ${CYAN}${FQDN_WINGS}${NC}"
    echo -e "  ${CYAN}3.${NC} Copy config ke ${YELLOW}/etc/pterodactyl/config.yml${NC}"
    echo -e "  ${CYAN}4.${NC} Jalankan: ${YELLOW}sudo systemctl start wings${NC}"
    echo ""
    echo -e "  ${YELLOW}⚠ Segera ganti password admin setelah login!${NC}"
    echo ""
    print_separator

    # SSL
    if is_valid_domain "$FQDN_PANEL"; then
        echo ""
        if confirm_action "Apakah Anda ingin menginstal SSL untuk Panel?"; then
            setup_ssl_panel
        fi
    fi

    if is_valid_domain "$FQDN_WINGS"; then
        echo ""
        if confirm_action "Apakah Anda ingin menginstal SSL untuk Wings?"; then
            setup_ssl_wings
        fi
    fi
}

# Versi silent untuk instalasi gabungan (tanpa prompt berulang)
install_panel_silent() {
    log_step "Memulai instalasi Panel..."

    install_dependencies
    install_php
    install_composer
    install_mariadb
    install_redis
    install_nginx
    install_certbot

    log_step "Mendownload Panel..."
    mkdir -p "$PANEL_DIR"
    cd "$PANEL_DIR"

    curl -Lo panel.tar.gz https://github.com/pterodactyl/panel/releases/latest/download/panel.tar.gz
    tar -xzvf panel.tar.gz
    rm -f panel.tar.gz
    chmod -R 755 storage/* bootstrap/cache/

    cp .env.example .env
    COMPOSER_ALLOW_SUPERUSER=1 composer install --no-dev --optimize-autoloader --no-interaction

    php artisan key:generate --force

    php artisan p:environment:setup \
        --author="admin@${FQDN_PANEL}" \
        --url="http://${FQDN_PANEL}" \
        --timezone="Asia/Jakarta" \
        --cache="redis" \
        --session="redis" \
        --queue="redis" \
        --redis-host="127.0.0.1" \
        --redis-pass="" \
        --redis-port="6379" \
        --settings-ui=true \
        --telemetry=false \
        --no-interaction

    php artisan p:environment:database \
        --host="127.0.0.1" \
        --port="3306" \
        --database="${DB_NAME}" \
        --username="${DB_USER}" \
        --password="${DB_PASS}" \
        --no-interaction

    php artisan migrate --seed --force

    php artisan p:user:make \
        --email="admin@${FQDN_PANEL}" \
        --username="admin" \
        --name-first="Admin" \
        --name-last="User" \
        --password="1" \
        --admin=1 \
        --no-interaction

    chown -R www-data:www-data "$PANEL_DIR"/*

    (crontab -l 2>/dev/null; echo "* * * * * php ${PANEL_DIR}/artisan schedule:run >> /dev/null 2>&1") | sort -u | crontab -

    cat > /etc/systemd/system/pteroq.service <<EOF
[Unit]
Description=Pterodactyl Queue Worker
After=redis-server.service

[Service]
User=www-data
Group=www-data
Restart=always
ExecStart=/usr/bin/php ${PANEL_DIR}/artisan queue:work --queue=high,standard,low --sleep=3 --tries=3
StartLimitInterval=180
StartLimitBurst=30
RestartSec=5s

[Install]
WantedBy=multi-user.target
EOF

    systemctl enable pteroq
    systemctl start pteroq

    configure_nginx_panel

    log_success "Panel berhasil diinstal."
}

install_wings_silent() {
    log_step "Memulai instalasi Wings..."

    install_docker

    mkdir -p /etc/pterodactyl

    ARCH=$(uname -m)
    case "$ARCH" in
        x86_64|amd64) WINGS_ARCH="amd64" ;;
        aarch64|arm64) WINGS_ARCH="arm64" ;;
        *) log_error "Arsitektur tidak didukung!"; exit 1 ;;
    esac

    curl -L -o /usr/local/bin/wings \
        "https://github.com/pterodactyl/wings/releases/latest/download/wings_linux_${WINGS_ARCH}"

    chmod u+x /usr/local/bin/wings

    cat > /etc/systemd/system/wings.service <<EOF
[Unit]
Description=Pterodactyl Wings Daemon
After=docker.service
Requires=docker.service
PartOf=docker.service

[Service]
User=root
WorkingDirectory=/etc/pterodactyl
LimitNOFILE=4096
PIDFile=/var/run/wings/daemon.pid
ExecStart=/usr/local/bin/wings
Restart=on-failure
StartLimitInterval=180
StartLimitBurst=30
RestartSec=5s

[Install]
WantedBy=multi-user.target
EOF

    systemctl enable wings

    log_success "Wings berhasil diinstal."
}

# ========================== UNINSTAL ==========================

uninstall_panel() {
    print_banner
    echo -e "${RED}${BOLD}  ▸ Uninstal Panel Pterodactyl${NC}\n"
    print_separator

    if [[ ! -d "$PANEL_DIR" ]]; then
        log_warn "Panel tidak ditemukan di ${PANEL_DIR}"
        echo -e -n "\nTekan Enter untuk kembali..."
        read -r
        return
    fi

    echo -e "${RED}⚠  PERINGATAN: Semua data panel akan dihapus!${NC}"
    echo ""

    if ! confirm_action "Apakah Anda yakin ingin menghapus Panel?"; then
        return
    fi

    log_step "Menghapus Panel Pterodactyl..."

    # Stop services
    systemctl stop pteroq 2>/dev/null || true
    systemctl disable pteroq 2>/dev/null || true
    rm -f /etc/systemd/system/pteroq.service

    # Hapus cron
    crontab -l 2>/dev/null | grep -v "pterodactyl" | crontab - 2>/dev/null || true

    # Hapus Nginx config
    rm -f /etc/nginx/sites-enabled/pterodactyl.conf
    rm -f /etc/nginx/sites-available/pterodactyl.conf
    systemctl restart nginx 2>/dev/null || true

    # Hapus database
    log_info "Menghapus database..."
    mysql -u root -e "DROP DATABASE IF EXISTS ${DB_NAME};" 2>/dev/null || true
    mysql -u root -e "DROP USER IF EXISTS '${DB_USER}'@'127.0.0.1';" 2>/dev/null || true
    mysql -u root -e "FLUSH PRIVILEGES;" 2>/dev/null || true

    # Hapus file panel
    rm -rf "$PANEL_DIR"

    systemctl daemon-reload

    echo ""
    log_success "Panel Pterodactyl berhasil dihapus!"
    echo ""
    print_separator
    echo -e -n "\nTekan Enter untuk kembali..."
    read -r
}

uninstall_wings() {
    print_banner
    echo -e "${RED}${BOLD}  ▸ Uninstal Wings${NC}\n"
    print_separator

    if [[ ! -f "$WINGS_BIN" ]]; then
        log_warn "Wings tidak ditemukan di ${WINGS_BIN}"
        echo -e -n "\nTekan Enter untuk kembali..."
        read -r
        return
    fi

    echo -e "${RED}⚠  PERINGATAN: Wings dan semua data server game akan dihapus!${NC}"
    echo ""

    if ! confirm_action "Apakah Anda yakin ingin menghapus Wings?"; then
        return
    fi

    log_step "Menghapus Wings..."

    # Stop service
    systemctl stop wings 2>/dev/null || true
    systemctl disable wings 2>/dev/null || true
    rm -f /etc/systemd/system/wings.service

    # Hapus binary
    rm -f "$WINGS_BIN"

    # Hapus konfigurasi (opsional)
    if confirm_action "Hapus juga konfigurasi Wings di /etc/pterodactyl?"; then
        rm -rf /etc/pterodactyl
        log_info "Konfigurasi Wings dihapus."
    fi

    # Hapus data server (opsional)
    if [[ -d "/var/lib/pterodactyl" ]]; then
        if confirm_action "Hapus juga data server game di /var/lib/pterodactyl?"; then
            rm -rf /var/lib/pterodactyl
            log_info "Data server game dihapus."
        fi
    fi

    # Tanya apakah mau hapus Docker juga
    if confirm_action "Hapus Docker juga? (Tidak disarankan jika Docker digunakan untuk hal lain)"; then
        apt remove -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin 2>/dev/null || true
        apt autoremove -y
        log_info "Docker dihapus."
    fi

    systemctl daemon-reload

    echo ""
    log_success "Wings berhasil dihapus!"
    echo ""
    print_separator
    echo -e -n "\nTekan Enter untuk kembali..."
    read -r
}

uninstall_all() {
    print_banner
    echo -e "${RED}${BOLD}  ▸ Uninstal Semua (Panel + Wings)${NC}\n"
    print_separator

    echo -e "${RED}╔══════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${RED}║  ⚠  PERINGATAN: Semua komponen Pterodactyl akan dihapus!   ║${NC}"
    echo -e "${RED}║     Termasuk: Panel, Wings, Database, dan Data Server      ║${NC}"
    echo -e "${RED}╚══════════════════════════════════════════════════════════════╝${NC}"
    echo ""

    if ! confirm_action "Apakah Anda BENAR-BENAR yakin ingin menghapus SEMUA?"; then
        return
    fi

    echo ""

    # ---- Hapus Panel ----
    log_step "Menghapus Panel..."

    systemctl stop pteroq 2>/dev/null || true
    systemctl disable pteroq 2>/dev/null || true
    rm -f /etc/systemd/system/pteroq.service

    crontab -l 2>/dev/null | grep -v "pterodactyl" | crontab - 2>/dev/null || true

    rm -f /etc/nginx/sites-enabled/pterodactyl.conf
    rm -f /etc/nginx/sites-available/pterodactyl.conf
    systemctl restart nginx 2>/dev/null || true

    mysql -u root -e "DROP DATABASE IF EXISTS ${DB_NAME};" 2>/dev/null || true
    mysql -u root -e "DROP USER IF EXISTS '${DB_USER}'@'127.0.0.1';" 2>/dev/null || true
    mysql -u root -e "FLUSH PRIVILEGES;" 2>/dev/null || true

    rm -rf "$PANEL_DIR"

    log_success "Panel dihapus."

    # ---- Hapus Wings ----
    log_step "Menghapus Wings..."

    systemctl stop wings 2>/dev/null || true
    systemctl disable wings 2>/dev/null || true
    rm -f /etc/systemd/system/wings.service
    rm -f "$WINGS_BIN"
    rm -rf /etc/pterodactyl
    rm -rf /var/lib/pterodactyl

    log_success "Wings dihapus."

    # ---- Hapus Docker (opsional) ----
    if confirm_action "Hapus Docker juga?"; then
        apt remove -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin 2>/dev/null || true
        apt autoremove -y
        log_success "Docker dihapus."
    fi

    # ---- Hapus dependensi (opsional) ----
    if confirm_action "Hapus juga PHP, MariaDB, Redis, dan Nginx?"; then
        apt remove -y --purge \
            "php${PHP_VERSION}*" \
            mariadb-server mariadb-client \
            redis-server \
            nginx \
            certbot python3-certbot-nginx 2>/dev/null || true
        apt autoremove -y
        log_success "Dependensi dihapus."
    fi

    systemctl daemon-reload

    echo ""
    print_separator
    echo -e "${GREEN}${BOLD}  ✔ Semua komponen Pterodactyl berhasil dihapus!${NC}"
    print_separator
    echo ""
    echo -e -n "Tekan Enter untuk kembali..."
    read -r
}

# ========================== MENU UNINSTAL ==========================

uninstall_menu() {
    while true; do
        print_banner
        echo -e "${RED}${BOLD}  ▸ Menu Uninstal${NC}\n"
        print_separator
        echo ""
        echo -e "  ${RED}1)${NC}  Uninstal Panel"
        echo -e "  ${RED}2)${NC}  Uninstal Wings"
        echo -e "  ${RED}3)${NC}  Uninstal Semua (Panel + Wings)"
        echo ""
        echo -e "  ${DIM}0)  Kembali ke menu utama${NC}"
        echo ""
        print_separator
        echo -e -n "${CYAN}  ➜ Pilih opsi [0-3]: ${NC}"
        read -r choice

        case $choice in
            1) uninstall_panel ;;
            2) uninstall_wings ;;
            3) uninstall_all ;;
            0) return ;;
            *)
                log_error "Pilihan tidak valid!"
                sleep 1
                ;;
        esac
    done
}

# ========================== MENU UTAMA ==========================

main_menu() {
    check_root
    check_os

    while true; do
        print_banner
        echo -e "  ${DIM}Server IP: $(hostname -I 2>/dev/null | awk '{print $1}')${NC}"
        echo -e "  ${DIM}OS: $(lsb_release -ds 2>/dev/null || echo 'Ubuntu')${NC}"
        echo ""
        print_separator
        echo ""
        echo -e "  ${GREEN}1)${NC}  Instal Panel"
        echo -e "  ${GREEN}2)${NC}  Instal Wings"
        echo -e "  ${GREEN}3)${NC}  Instal Panel + Wings"
        echo -e "  ${RED}4)${NC}  Uninstal"
        echo ""
        echo -e "  ${DIM}0)  Keluar${NC}"
        echo ""
        print_separator
        echo -e -n "${CYAN}  ➜ Pilih opsi [0-4]: ${NC}"
        read -r choice

        case $choice in
            1) install_panel ;;
            2) install_wings ;;
            3) install_both ;;
            4) uninstall_menu ;;
            0)
                echo ""
                log_info "Terima kasih! Sampai jumpa."
                echo ""
                exit 0
                ;;
            *)
                log_error "Pilihan tidak valid!"
                sleep 1
                ;;
        esac
    done
}

# ========================== RUN ==========================
main_menu
