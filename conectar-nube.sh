#!/usr/bin/env bash
set -euo pipefail

DRIVE_FOLDER_ID="1mNiF9wqTDB7sfNjhRGoTt7BqeadeRPxg"

if [[ "${EUID}" -ne 0 ]]; then
  exec sudo bash "$0" "$@"
fi

obtener_ip_local() {
  hostname -I 2>/dev/null | awk '{print $1}'
}

obtener_ip_tailscale() {
  if command -v tailscale >/dev/null 2>&1; then
    tailscale ip -4 2>/dev/null | head -n1 || true
  fi
}

mostrar_panel() {
  local ip_local ip_ts
  ip_local="$(obtener_ip_local)"
  ip_ts="$(obtener_ip_tailscale)"

  echo ""
  echo "=============================================================="
  echo "   ESTADO Y DIRECCIONES WEB DE TU SERVIDOR BEELINK"
  echo "=============================================================="
  echo "Dentro de tu casa (Wi-Fi):"
  echo "  - Panel Principal (CasaOS):    http://${ip_local}"
  echo "  - Peliculas/Series (Jellyfin): http://${ip_local}:8096"
  echo "  - Musica (Navidrome):          http://${ip_local}:4533"
  echo "  - Descargas (qBittorrent):     http://${ip_local}:8085"
  echo "  - Claves (Vaultwarden):        http://${ip_local}:8222"
  if [[ -n "$ip_ts" ]]; then
    echo ""
    echo "Fuera de tu casa (con Tailscale encendido):"
    echo "  - Panel Principal (CasaOS):    http://${ip_ts}"
    echo "  - Peliculas/Series (Jellyfin): http://${ip_ts}:8096"
    echo "  - Musica (Navidrome):          http://${ip_ts}:4533"
    echo "  - Descargas (qBittorrent):     http://${ip_ts}:8085"
    echo "  - Claves (Vaultwarden):        http://${ip_ts}:8222"
  fi
  echo ""
  if systemctl is-active --quiet rclone-gdrive.service; then
    echo "Estado Google Drive: CONECTADO en /mnt/media/gdrive"
    ls -1 /mnt/media/gdrive 2>/dev/null | sed 's/^/   * /' || true
  else
    echo "Estado Google Drive: PENDIENTE DE VINCULAR (usa la opcion 2)"
  fi
  echo "=============================================================="
}

conectar_tailscale() {
  echo ""
  echo "Iniciando vinculacion de Tailscale..."
  echo "Abre en tu celular o PC el enlace que aparecera abajo e inicia sesion:"
  echo ""
  tailscale up
  echo ""
  echo "Tailscale vinculado con exito. Tu IP remota es: $(obtener_ip_tailscale)"
}

conectar_gdrive() {
  echo ""
  echo "=============================================================="
  echo "   CONECTAR CARPETA 'SERVIDOR CASA MOVIES' DE GOOGLE DRIVE"
  echo "=============================================================="
  echo "En tu PC con Windows abre PowerShell, ejecuta:"
  echo "   winget install Rclone.Rclone"
  echo "   rclone authorize \"drive\""
  echo "Copia el bloque que empieza con {\"access_token\"...} y pegalo aqui."
  echo ""
  mkdir -p /root/.config/rclone

  read -r -p "Pega el token JSON aqui: " RAW_TOKEN

  # Extraer limpiamente desde la primera llave '{' hasta la ultima '}'
  RCLONE_TOKEN="$(echo "$RAW_TOKEN" | sed -n 's/.*\({.*}\).*/\1/p')"

  if [[ -z "$RCLONE_TOKEN" ]]; then
    echo "No se detecto un token JSON valido. Intenta de nuevo."
    return 1
  fi

  cat > /root/.config/rclone/rclone.conf <<EOF
[gdrive]
type = drive
scope = drive
root_folder_id = ${DRIVE_FOLDER_ID}
token = ${RCLONE_TOKEN}
team_drive =
EOF

  chmod 600 /root/.config/rclone/rclone.conf
  echo "Activando montaje automatico de Google Drive..."
  fusermount3 -uz /mnt/media/gdrive 2>/dev/null || true
  mkdir -p /mnt/media/gdrive
  systemctl daemon-reload
  systemctl enable rclone-gdrive.service
  systemctl restart rclone-gdrive.service
  sleep 3

  if systemctl is-active --quiet rclone-gdrive.service; then
    echo "Google Drive conectado correctamente en /mnt/media/gdrive:"
    ls -la /mnt/media/gdrive
    echo "Reiniciando contenedores multimedia..."
    docker compose -f /srv/servidor/docker-compose.yml restart jellyfin navidrome || true
  else
    echo "Hubo un problema al montar Google Drive. Revisa: journalctl -u rclone-gdrive.service -n 30"
  fi
}

while true; do
  echo ""
  echo "================ ASISTENTE SERVIDOR BEELINK ================"
  echo "1) Conectar Tailscale (para ver peliculas fuera de casa)"
  echo "2) Conectar Google Drive (carpeta SERVIDOR CASA MOVIES)"
  echo "3) Ver mis direcciones web y estado del servidor"
  echo "4) Reiniciar programas (Jellyfin, Navidrome, qBittorrent, Vaultwarden)"
  echo "5) Salir"
  echo "============================================================"
  read -r -p "Elige un numero (1-5): " OPCION

  case "$OPCION" in
    1) conectar_tailscale ;;
    2) conectar_gdrive ;;
    3) mostrar_panel ;;
    4)
      systemctl restart rclone-gdrive.service || true
      docker compose -f /srv/servidor/docker-compose.yml up -d --force-recreate
      echo "Programas reiniciados."
      ;;
    5) exit 0 ;;
    *) echo "Opcion no valida." ;;
  esac
done
