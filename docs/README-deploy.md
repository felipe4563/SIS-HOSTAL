# Despliegue de Hostal Suri (hostalsuri.rusoft.dev)

GitHub Actions construye las imágenes Docker con cada push a `main` y las
publica en ghcr.io (`hostal-api` y `hostal-frontend`). El VPS no construye
nada: solo descarga la imagen del commit y levanta los contenedores.

| Pieza | Dónde corre |
|---|---|
| Frontend (React + Vite) | contenedor `frontend`, `127.0.0.1:3110` |
| API (Express + Python para fotos 360°) | contenedor `api`, red del host, `127.0.0.1:4000` |
| Base de datos | MariaDB instalado en el VPS, base `bd_hostal` |
| HTTPS | nginx del VPS + certbot |
| Fotos subidas | `backend/uploads` del VPS (montado en el contenedor) |

Archivos:

- `.github/workflows/imagenes.yml`: construye y publica las imágenes.
- `docker-compose.yml`: servicios, puertos y volúmenes.
- `deploy.sh`: deploy de todos los días.
- `setup-vps.sh`: primera instalación en un VPS vacío.
- `nginx/hostalsuri.rusoft.dev.conf`: sitio del nginx del VPS.
- `frontend/.env.production`: URLs públicas del frontend.

## Primera instalación (una sola vez)

1. **DNS**: registro A de `hostalsuri.rusoft.dev` apuntando a la IP del VPS.
2. **GitHub → Actions**: el workflow *Imágenes Docker* del último commit debe
   estar en ✅.
3. **GitHub → perfil → Packages**: en `hostal-api` y `hostal-frontend`,
   *Package settings* → *Change visibility* → **Public**.
4. **Google Cloud Console → Credenciales** → cliente OAuth: agregar
   `https://hostalsuri.rusoft.dev` en *Orígenes de JavaScript autorizados*.
5. En el VPS:

   ```bash
   mkdir -p ~/SISTEMAS && cd ~/SISTEMAS
   git clone https://github.com/felipe4563/SIS-HOSTAL.git
   cd SIS-HOSTAL
   bash setup-vps.sh
   ```

   Si faltan programas, el script dice el `apt install` exacto. Se puede
   correr las veces que haga falta.

6. Completar los datos de Red Enlace (pagos) en `backend/.env` y reiniciar:

   ```bash
   nano backend/.env
   docker compose restart api
   ```

## Uso diario

1. `git push` a `main`.
2. En el VPS: `bash deploy.sh`. Si Actions todavía está construyendo, espera
   solo (hasta 15 min).

## Cosas útiles

```bash
docker compose ps                  # estado
docker compose logs -f api         # logs del API
TAG=<sha del commit> docker compose up -d   # volver a una versión anterior
```

- Cambios de esquema de la base: se aplican a mano en MariaDB antes del
  deploy. Este sistema no tiene migraciones automáticas.
- Respaldo de la base: `sudo mysqldump bd_hostal > respaldo.sql`.
- Respaldo de fotos: carpeta `backend/uploads`.
