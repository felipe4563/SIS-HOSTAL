#!/usr/bin/env bash
# Primera instalación del hostal en un VPS vacío.
# Uso (en el VPS, dentro del repo clonado):  bash setup-vps.sh
#
# Se puede correr varias veces: lo que ya está hecho no lo repite.
#
#   1. Revisa que estén Docker (con compose), nginx, MariaDB y certbot.
#   2. Crea la base bd_hostal y su usuario, e importa bd/bd_hostal_nuevo.sql
#      si la base está vacía.
#   3. Crea backend/.env con la clave de la base y un JWT_SECRET al azar.
#   4. Instala el sitio de nginx (nginx/hostalsuri.rusoft.dev.conf) y saca el
#      certificado HTTPS con certbot.
#   5. Corre deploy.sh, que descarga las imágenes y levanta los contenedores.
#
# Para los deploys de todos los días se usa solo deploy.sh.

set -euo pipefail

DOMINIO="hostalsuri.rusoft.dev"
DB_NAME="bd_hostal"
DB_USER="hostal"
IMAGEN_API="ghcr.io/felipe4563/hostal-api:latest"

paso() { echo; echo "==> $*"; }
falla() { echo; echo "ERROR: $*" >&2; exit 1; }

# Primer puerto libre desde $1 (el VPS tiene varios sistemas y puertos tomados).
puerto_libre() {
  local p=$1
  while ss -ltn "( sport = :$p )" | grep -q LISTEN; do
    p=$((p + 1))
  done
  echo "$p"
}

# Valor de VARIABLE=valor en un archivo .env (vacío si no está).
leer_env() {
  [ -f "$1" ] && sed -n "s/^$2=//p" "$1" | tr -d '\r' | tail -n 1 || true
}

main() {
  cd "$(dirname "${BASH_SOURCE[0]}")"

  # ------------------------------------------------------------------ 1
  paso "Revisando programas necesarios..."
  local falta=()
  docker compose version >/dev/null 2>&1 || falta+=("docker.io docker-compose-v2")
  command -v nginx   >/dev/null 2>&1 || falta+=("nginx")
  command -v mysql   >/dev/null 2>&1 || falta+=("mariadb-server")
  command -v certbot >/dev/null 2>&1 || falta+=("certbot python3-certbot-nginx")
  if [ ${#falta[@]} -gt 0 ]; then
    falla "Faltan programas. Instálalos con:
    sudo apt update && sudo apt install -y ${falta[*]}
y vuelve a correr: bash setup-vps.sh"
  fi
  if ! docker info >/dev/null 2>&1; then
    falla "Tu usuario no puede usar Docker. Corre:
    sudo usermod -aG docker \$USER
cierra la sesión SSH, vuelve a entrar y corre de nuevo: bash setup-vps.sh"
  fi
  echo "    Todo instalado."

  paso "Revisando que las imágenes de ghcr.io se puedan descargar..."
  if ! docker pull -q "$IMAGEN_API" >/dev/null 2>&1; then
    falla "No se pudo descargar $IMAGEN_API.
  - Si GitHub Actions no terminó, espera el ✅ en
    https://github.com/felipe4563/SIS-HOSTAL/actions
  - Si ya terminó, las imágenes siguen privadas: en GitHub -> tu perfil ->
    Packages -> hostal-api y hostal-frontend -> Package settings ->
    Change visibility -> Public."
  fi
  echo "    OK."

  # Puertos: si ya se eligieron en una corrida anterior, se reutilizan; si no,
  # se busca el primero libre. El del API queda en backend/.env (PORT) y el
  # del frontend en .env de la raíz (FRONT_PORT, lo lee docker compose).
  paso "Eligiendo puertos..."
  local API_PORT FRONT_PORT
  API_PORT=$(leer_env backend/.env PORT)
  [ -n "$API_PORT" ] || API_PORT=$(puerto_libre 4020)
  FRONT_PORT=$(leer_env .env FRONT_PORT)
  if [ -z "$FRONT_PORT" ]; then
    FRONT_PORT=$(puerto_libre 3120)
    echo "FRONT_PORT=$FRONT_PORT" > .env
  fi
  echo "    API: 127.0.0.1:$API_PORT    Frontend: 127.0.0.1:$FRONT_PORT"

  # ------------------------------------------------------------------ 2 y 3
  if [ -f backend/.env ]; then
    paso "backend/.env ya existe: no se toca la base ni el .env."
  else
    paso "Creando la base '$DB_NAME' y el usuario '$DB_USER'..."
    local db_pass jwt
    # Mayúscula, minúscula, número y símbolo: lo pide la política de
    # contraseñas (validate_password) del MySQL del VPS. El "_" no rompe ni
    # el SQL ni el .env.
    db_pass="Hs_$(openssl rand -hex 16)_9Q"
    jwt=$(openssl rand -hex 32)
    # Dos usuarios porque, según la config de MariaDB, la conexión desde el
    # contenedor puede llegar como 'localhost' o como '127.0.0.1'.
    sudo mysql <<SQL
CREATE DATABASE IF NOT EXISTS \`$DB_NAME\` CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
CREATE USER IF NOT EXISTS '$DB_USER'@'localhost' IDENTIFIED BY '$db_pass';
CREATE USER IF NOT EXISTS '$DB_USER'@'127.0.0.1' IDENTIFIED BY '$db_pass';
ALTER USER '$DB_USER'@'localhost' IDENTIFIED BY '$db_pass';
ALTER USER '$DB_USER'@'127.0.0.1' IDENTIFIED BY '$db_pass';
GRANT ALL PRIVILEGES ON \`$DB_NAME\`.* TO '$DB_USER'@'localhost';
GRANT ALL PRIVILEGES ON \`$DB_NAME\`.* TO '$DB_USER'@'127.0.0.1';
FLUSH PRIVILEGES;
SQL

    local tablas
    tablas=$(sudo mysql -N -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='$DB_NAME'")
    if [ "$tablas" -eq 0 ]; then
      echo "    Base vacía: importando bd/bd_hostal_nuevo.sql..."
      sudo mysql "$DB_NAME" < bd/bd_hostal_nuevo.sql
    else
      echo "    La base ya tiene $tablas tablas: no se importa nada."
    fi

    paso "Creando backend/.env..."
    umask 077
    cat > backend/.env <<ENV
PORT=$API_PORT
HOST=127.0.0.1

DB_HOST=127.0.0.1
DB_PORT=3306
DB_USER=$DB_USER
DB_PASSWORD=$db_pass
DB_NAME=$DB_NAME

JWT_SECRET=$jwt

GOOGLE_CLIENT_ID=995146012674-li1svsbeuklpmb08a1ca90ut6ol9h0j7.apps.googleusercontent.com

# Red Enlace / EnlazateOnline (pagos). Completar con los datos reales.
RED_ENLACE_USERNAME=
RED_ENLACE_ACCOUNT_ID=
RED_ENLACE_KEY_WEBSERVICE=
RED_ENLACE_ENVIRONMENT=production

FRONTEND_URL=https://$DOMINIO
BACKEND_URL=https://$DOMINIO
CORS_ORIGINS=https://$DOMINIO
ENV
    umask 022
    echo "    Listo (permisos 600: solo tu usuario lo puede leer)."
  fi

  if grep -qE '^RED_ENLACE_(USERNAME|ACCOUNT_ID|KEY_WEBSERVICE)=$' backend/.env; then
    echo
    echo "    AVISO: faltan los datos de Red Enlace en backend/.env."
    echo "    El sistema funciona, pero los pagos en línea no, hasta que los completes"
    echo "    (nano backend/.env) y reinicies el API: docker compose restart api"
  fi

  # ------------------------------------------------------------------ 4
  local sitio="/etc/nginx/sites-available/$DOMINIO"
  if [ -f "$sitio" ]; then
    paso "El sitio de nginx ya existe ($sitio): no se toca."
  else
    paso "Instalando el sitio de nginx..."
    # La plantilla trae 4020 y 3120: se cambian por los puertos elegidos.
    sed -e "s/127\.0\.0\.1:4020/127.0.0.1:$API_PORT/g" \
        -e "s/127\.0\.0\.1:3120/127.0.0.1:$FRONT_PORT/g" \
        "nginx/$DOMINIO.conf" | sudo tee "$sitio" >/dev/null
    sudo ln -sf "$sitio" "/etc/nginx/sites-enabled/$DOMINIO"
    sudo nginx -t
    sudo systemctl reload nginx
  fi

  # Lo que importa es que el SITIO tenga HTTPS, no solo que exista el
  # certificado (puede quedar de una instalación anterior). --reinstall usa el
  # certificado existente si lo hay, sin pedir uno nuevo.
  if sudo grep -q "listen 443" "$sitio"; then
    paso "El sitio ya tiene HTTPS."
  else
    paso "Configurando HTTPS (el DNS de $DOMINIO debe apuntar a este VPS)..."
    sudo certbot --nginx -d "$DOMINIO" --redirect --reinstall
  fi

  # ------------------------------------------------------------------ 5
  paso "Desplegando con deploy.sh..."
  echo "    Al final verás los logs del API. Busca 'Servidor corriendo en puerto $API_PORT'"
  echo "    y sal con Ctrl+C: los contenedores siguen corriendo."
  echo "    Después abre https://$DOMINIO"
  exec bash deploy.sh
}

main "$@"
