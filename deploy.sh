#!/usr/bin/env bash
# Actualiza y redespliega el hostal en el VPS.
# Uso: bash deploy.sh
#
# Qué hace:
#   1. Trae los últimos cambios de git (rama actual).
#   2. Descarga de ghcr.io las imágenes de ese commit. Las construye GitHub
#      Actions (.github/workflows/imagenes.yml) con cada push a main: el VPS
#      no construye nada, así que no gasta RAM ni CPU. Si Actions todavía no
#      terminó, espera hasta 15 minutos.
#   3. La primera vez, apaga el backend viejo de PM2 (hostal-api), que ocupa
#      el mismo puerto que el contenedor.
#   4. Recrea solo los contenedores que cambiaron.
#   5. Limpia imágenes viejas de ESTE sistema, sin tocar las de otros.
#
# Base de datos: sigue siendo el MariaDB del VPS. Este sistema no tiene
# migraciones automáticas; los cambios de esquema se aplican a mano, antes
# del deploy, como hasta ahora.
#
# Volver a una versión anterior: TAG=<sha del commit> docker compose up -d
#
# No toca la config de nginx del sistema ni los certificados HTTPS: eso vive
# en /etc/nginx/ del VPS.

set -euo pipefail

# Todo va dentro de main: bash lee la función entera antes de ejecutarla, así
# el git pull de abajo puede cambiar este mismo archivo sin romper la
# ejecución en curso.
main() {
  cd "$(dirname "${BASH_SOURCE[0]}")"

  # backend/uploads queda fuera de la revisión: hay fotos viejas versionadas
  # en git y el sistema las borra o reemplaza al editar habitaciones.
  echo "==> Verificando que no haya cambios sin commitear en archivos versionados..."
  if ! git diff --quiet -- . ':(exclude)backend/uploads' \
     || ! git diff --cached --quiet -- . ':(exclude)backend/uploads'; then
    echo "Hay cambios locales sin commitear en el servidor. Abortando para no perderlos:"
    git status --porcelain --untracked-files=no -- . ':(exclude)backend/uploads'
    exit 1
  fi

  local rama
  rama=$(git rev-parse --abbrev-ref HEAD)
  echo "==> Actualizando rama '$rama' desde origin..."
  git fetch origin
  git pull --ff-only origin "$rama"

  export TAG
  TAG=$(git rev-parse HEAD)
  echo "==> Descargando imágenes del commit ${TAG:0:7} desde ghcr.io..."
  local intento
  for intento in $(seq 1 30); do
    if docker compose pull --quiet api frontend 2>/dev/null; then
      break
    fi
    if [ "$intento" -eq 30 ]; then
      echo "Las imágenes del commit ${TAG:0:7} no aparecieron en ghcr.io."
      echo "Revisa GitHub -> Actions: el build pudo haber fallado."
      echo "Producción sigue con la versión anterior."
      exit 1
    fi
    echo "    Todavía no están (¿GitHub Actions sigue construyendo?). Reintento en 30 s... ($intento/30)"
    sleep 30
  done

  # Solo pasa en el primer deploy con Docker: el contenedor api usa la red
  # del host y el mismo PORT, así que PM2 tiene que soltar el puerto.
  if command -v pm2 >/dev/null 2>&1 && pm2 describe hostal-api >/dev/null 2>&1; then
    echo "==> Apagando el backend viejo de PM2 (hostal-api)..."
    pm2 delete hostal-api
    pm2 save
  fi

  echo "==> Recreando contenedores con las imágenes nuevas..."
  docker compose up -d --no-build --remove-orphans

  # Solo las de este sistema (por su etiqueta): las de los otros sistemas del
  # VPS no se tocan. Las que usan los contenedores en marcha tampoco.
  echo "==> Limpiando imágenes viejas sin usar..."
  docker image prune -af --filter "label=org.opencontainers.image.source=https://github.com/felipe4563/SIS-HOSTAL"

  echo "==> Estado actual de los servicios:"
  docker compose ps

  echo "==> Últimos logs de la API (Ctrl+C para salir):"
  docker compose logs -f --tail=50 api
}

main "$@"
