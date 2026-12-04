# Frontend del hostal (React + Vite), servido como archivos estáticos con nginx.
#
# Vite mete las variables VITE_* en el JavaScript al construir, no al
# arrancar. Las de producción vienen de frontend/.env.production.
FROM node:20-bookworm-slim AS build
WORKDIR /app
COPY package*.json ./
RUN npm install
COPY . .
RUN npm run build

FROM nginx:1.27-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist /usr/share/nginx/html
EXPOSE 80
