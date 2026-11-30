# Frontend del hostal (React + Vite), servido como archivos estáticos con nginx.
#
# Vite mete las variables VITE_* en el JavaScript al construir, no al
# arrancar. En GitHub Actions no existe el .env del servidor, así que llegan
# como build-args (ver .github/workflows/imagenes.yml).
FROM node:20-bookworm-slim AS build
WORKDIR /app

ARG VITE_API_URL
ARG VITE_BASE_URL
ARG VITE_GOOGLE_CLIENT_ID
ENV VITE_API_URL=$VITE_API_URL \
    VITE_BASE_URL=$VITE_BASE_URL \
    VITE_GOOGLE_CLIENT_ID=$VITE_GOOGLE_CLIENT_ID

COPY package*.json ./
RUN npm install
COPY . .
RUN npm run build

FROM nginx:1.27-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist /usr/share/nginx/html
EXPOSE 80
