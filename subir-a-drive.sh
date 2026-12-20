#!/usr/bin/env bash
set -euo pipefail

# Script para mover descargas finalizadas a SERVIDOR CASA MOVIES en Google Drive
# y liberar los 64 GB internos del Mini PC Beelink.
# Uso en qBittorrent (Ejecutar programa externo al finalizar):
#   /usr/local/bin/subir-a-drive.sh "%F" "%L"

RUTA_ARCHIVO="${1:-}"
CATEGORIA="${2:-Peliculas}"

if [[ -z "$RUTA_ARCHIVO" || ! -e "$RUTA_ARCHIVO" ]]; then
  echo "Uso: subir-a-drive.sh <ruta_archivo_o_carpeta> [Peliculas|Series|Anime|Musica]"
  exit 1
fi

case "${CATEGORIA,,}" in
  serie|series)
    DESTINO="gdrive:Series"
    ;;
  anime)
    DESTINO="gdrive:Anime"
    ;;
  musica|music)
    DESTINO="gdrive:Musica"
    ;;
  *)
    DESTINO="gdrive:Peliculas"
    ;;
esac

NOMBRE="$(basename "$RUTA_ARCHIVO")"
echo "[$(date)] Subiendo '$NOMBRE' a '$DESTINO'..." >> /var/log/subir-a-drive.log

if [[ -d "$RUTA_ARCHIVO" ]]; then
  rclone move "$RUTA_ARCHIVO" "$DESTINO/$NOMBRE" \
    --transfers 2 \
    --drive-chunk-size 32M \
    --delete-empty-src-dirs \
    --log-file /var/log/subir-a-drive.log \
    --log-level INFO
else
  rclone move "$RUTA_ARCHIVO" "$DESTINO/" \
    --transfers 2 \
    --drive-chunk-size 32M \
    --log-file /var/log/subir-a-drive.log \
    --log-level INFO
fi

echo "[$(date)] Subida completada: '$NOMBRE'" >> /var/log/subir-a-drive.log
