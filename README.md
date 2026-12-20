# Servidor Multimedia Casero — Mini PC Beelink (Intel Atom x5-Z8500)

Auto-instalador de **1 sola línea** diseñado específicamente para un **Mini PC Beelink T4 / BT4** (`Intel Atom x5-Z8500`, `4 GB RAM`, `64 GB eMMC`, `Wi-Fi 5G`) conectado a **Google Drive (`SERVIDOR CASA MOVIES`)**.

## Instalación en 1 solo comando (sobre Debian 12 / 13 limpio)

```bash
curl -fsSL https://raw.githubusercontent.com/gilmuwu/servidor-casa-beelink/main/instalar.sh | bash
```

*(Si entraste con tu usuario normal en vez de `root`, usa `sudo bash` al final).*

## ¿Qué instala y optimiza automáticamente?

1. **Optimización de Hardware Ligero**:
   - Activa **ZRAM (`lz4`, 50%)** para estirar los **4 GB de RAM** sin desgastar el disco interno **64 GB eMMC**.
   - Limita los registros del sistema (`journald`) a `50 MB`.
   - Desactiva el modo de ahorro de energía del **Wi-Fi 5G (`iwlwifi`)** y bloquea la suspensión del equipo para que esté disponible **24/7**.
   - Instala drivers de aceleración de video por hardware Intel Cherry Trail (`i965-va-driver` / `VA-API`).
2. **CasaOS** (`http://IP_LOCAL`): Panel de control visual en página web.
3. **Montaje inteligente de Google Drive (`rclone-gdrive.service`)**:
   - Monta `SERVIDOR CASA MOVIES` en `/mnt/media/gdrive` en modo **solo lectura** con caché temporal máximo de `10 GB`.
4. **Jellyfin** (`http://IP_LOCAL:8096`): Servidor web y de aplicaciones para **Películas** (`/data/gdrive/Peliculas`), **Series** (`/data/gdrive/Series`) y **Anime** (`/data/gdrive/Anime`).
5. **Navidrome** (`http://IP_LOCAL:4533`): Servidor de **Música** tipo Spotify en español (`/media/gdrive/Musica`).
6. **qBittorrent Web** (`http://IP_LOCAL:8085`) + `subir-a-drive.sh`: Gestor web de descargas con subida automática a Google Drive.
7. **Vaultwarden** (`http://IP_LOCAL:8222`): Bóveda privada de contraseñas compatible con Bitwarden (~35 MB RAM).
8. **Tailscale**: Acceso seguro desde fuera de casa sin abrir puertos en el router.

## Asistente interactivo post-instalación

Después de correr el instalador, ejecuta en cualquier momento:

```bash
sudo conectar-nube
```

Permite vincular **Tailscale**, vincular **Google Drive** y consultar todas las direcciones web locales y remotas del servidor.
