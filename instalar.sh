#!/usr/bin/env bash
set -euo pipefail

REPO_RAW="https://raw.githubusercontent.com/gilmuwu/servidor-casa-beelink/main"

echo "=============================================================="
echo "  AUTO-INSTALADOR SERVIDOR MULTIMEDIA BEELINK (ATOM x5-Z8500)"
echo "  4 GB RAM | 64 GB eMMC | Wi-Fi 5G | Google Drive 5 TB"
echo "=============================================================="

if [[ "${EUID}" -ne 0 ]]; then
  if command -v sudo >/dev/null 2>&1; then
    echo "Elevando permisos con sudo..."
    exec sudo -E bash -c "curl -fsSL ${REPO_RAW}/instalar.sh | bash"
  else
    echo "ERROR: Ejecuta primero 'su -' (escribe tu clave de root) y vuelve a pegar el comando."
    exit 1
  fi
fi

export DEBIAN_FRONTEND=noninteractive

echo "[1/8] Configurando zona horaria (America/Bogota) y evitando suspension..."
timedatectl set-timezone America/Bogota || true
systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target || true

echo "[2/8] Instalando herramientas base, drivers Intel Cherry Trail y ZRAM..."
apt-get update -y
apt-get install -y \
  sudo curl wget ca-certificates gnupg fuse3 zram-tools \
  iw wireless-tools vainfo htop jq unzip openssh-server

# Driver de aceleracion de video para Intel Atom x5-Z8500 (Gen 8 Cherry Trail)
apt-get install -y i965-va-driver || true
apt-get install -y mesa-va-drivers || true

# Asegurar que el usuario principal pertenezca a sudo, video y render
USUARIO_NORMAL="$(awk -F: '$3 >= 1000 && $3 < 60000 {print $1; exit}' /etc/passwd || true)"
if [[ -n "$USUARIO_NORMAL" ]]; then
  usermod -aG sudo,video,render "$USUARIO_NORMAL" || true
fi

echo "[3/8] Optimizando los 4 GB de RAM (ZRAM) y protegiendo los 64 GB eMMC..."
cat > /etc/default/zramswap <<'EOF'
ALGO=lz4
PERCENT=50
PRIORITY=100
EOF
systemctl enable zramswap || true
systemctl restart zramswap || true

cat > /etc/sysctl.d/99-beelink-emmc.conf <<'EOF'
vm.swappiness=10
vm.vfs_cache_pressure=50
EOF
sysctl --system >/dev/null 2>&1 || true

mkdir -p /etc/systemd/journald.conf.d
cat > /etc/systemd/journald.conf.d/size-limit.conf <<'EOF'
[Journal]
SystemMaxUse=50M
RuntimeMaxUse=30M
EOF
systemctl restart systemd-journald || true

echo "[4/8] Blindando el Wi-Fi 5G para que nunca entre en modo sueno..."
cat > /etc/modprobe.d/iwlwifi-powersave.conf <<'EOF'
options iwlwifi power_save=0
EOF

if [[ -d /etc/NetworkManager/conf.d ]]; then
  cat > /etc/NetworkManager/conf.d/default-wifi-powersave-on.conf <<'EOF'
[connection]
wifi.powersave = 2
EOF
fi

cat > /usr/local/bin/wifi-nosleep.sh <<'EOF'
#!/usr/bin/env bash
for dev in /sys/class/net/wl*; do
  [[ -e "$dev" ]] || continue
  iface="$(basename "$dev")"
  iw dev "$iface" set power_save off 2>/dev/null || true
done
EOF
chmod +x /usr/local/bin/wifi-nosleep.sh

cat > /etc/systemd/system/wifi-nosleep.service <<'EOF'
[Unit]
Description=Desactivar ahorro de energia Wi-Fi en servidor Beelink
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/wifi-nosleep.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable --now wifi-nosleep.service || true

echo "[5/8] Instalando rclone y preparando el montaje seguro de Google Drive..."
if ! command -v rclone >/dev/null 2>&1; then
  curl -fsSL https://rclone.org/install.sh | bash || apt-get install -y rclone
fi

if ! grep -q "^user_allow_other" /etc/fuse.conf 2>/dev/null; then
  echo "user_allow_other" >> /etc/fuse.conf
fi

# /mnt/media/gdrive debe permanecer vacio antes del montaje FUSE3
mkdir -p /mnt/media/gdrive
mkdir -p /var/cache/rclone
mkdir -p /srv/servidor/config/{jellyfin,navidrome,qbittorrent,vaultwarden}
mkdir -p /srv/servidor/descargas
chown -R 1000:1000 /srv/servidor

cat > /etc/systemd/system/rclone-gdrive.service <<'EOF'
[Unit]
Description=Montaje Google Drive SERVIDOR CASA MOVIES (rclone)
After=network-online.target
Wants=network-online.target

[Service]
Type=notify
ExecStartPre=/bin/mkdir -p /mnt/media/gdrive /var/cache/rclone
ExecStart=/usr/bin/rclone mount gdrive: /mnt/media/gdrive \
  --config=/root/.config/rclone/rclone.conf \
  --allow-other \
  --read-only \
  --uid=1000 \
  --gid=1000 \
  --umask=022 \
  --dir-cache-time=12h \
  --poll-interval=1m \
  --vfs-cache-mode=full \
  --vfs-cache-dir=/var/cache/rclone \
  --vfs-cache-max-size=10G \
  --vfs-cache-max-age=6h \
  --vfs-read-chunk-size=32M \
  --vfs-read-chunk-size-limit=256M \
  --buffer-size=16M \
  --log-level=INFO
ExecStop=/bin/fusermount3 -uz /mnt/media/gdrive
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload

echo "[6/8] Instalando Docker y Panel Visual Web CasaOS..."
if ! command -v docker >/dev/null 2>&1; then
  curl -fsSL https://get.docker.com | sh
fi
systemctl enable --now docker || true

if ! command -v casaos >/dev/null 2>&1; then
  curl -fsSL https://get.casaos.io | bash || echo "Aviso: CasaOS reporto una advertencia, continuando con los contenedores..."
fi

if [[ -n "$USUARIO_NORMAL" ]] && getent group docker >/dev/null 2>&1; then
  usermod -aG docker "$USUARIO_NORMAL" || true
fi

echo "[7/8] Instalando Tailscale (acceso desde fuera de casa)..."
if ! command -v tailscale >/dev/null 2>&1; then
  curl -fsSL https://tailscale.com/install.sh | sh
fi

echo "[8/8] Descargando y encendiendo Jellyfin, Navidrome, qBittorrent y Vaultwarden..."
curl -fsSL "${REPO_RAW}/docker-compose.yml" -o /srv/servidor/docker-compose.yml
curl -fsSL "${REPO_RAW}/subir-a-drive.sh" -o /usr/local/bin/subir-a-drive.sh
curl -fsSL "${REPO_RAW}/conectar-nube.sh" -o /usr/local/bin/conectar-nube
chmod +x /usr/local/bin/subir-a-drive.sh /usr/local/bin/conectar-nube

docker compose -f /srv/servidor/docker-compose.yml up -d

IP_LOCAL="$(hostname -I 2>/dev/null | awk '{print $1}')"

echo ""
echo "=============================================================="
echo "  INSTALACION TERMINADA CON EXITO"
echo "=============================================================="
echo "Abre cualquiera de estas direcciones en el navegador de tu PC o celular:"
echo ""
echo "  1. Panel Visual CasaOS:        http://${IP_LOCAL}"
echo "  2. Peliculas/Series Jellyfin:  http://${IP_LOCAL}:8096"
echo "  3. Musica Navidrome:           http://${IP_LOCAL}:4533"
echo "  4. Descargas qBittorrent:      http://${IP_LOCAL}:8085"
echo "  5. Claves Vaultwarden:         http://${IP_LOCAL}:8222"
echo ""
echo "Siguiente paso: escribe 'sudo conectar-nube' para vincular tu Google Drive y Tailscale."
echo "=============================================================="
