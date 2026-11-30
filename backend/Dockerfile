# API del hostal (Express).
#
# Usa Debian slim y no Alpine porque el armado de fotos 360° llama a
# scripts/stitch360.py, que necesita Python con OpenCV, NumPy y Pillow. En
# Debian vienen como paquetes del sistema y no hay que compilar nada.
FROM node:20-bookworm-slim

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      python3 python3-opencv python3-numpy python3-pil tzdata \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY package*.json ./
RUN npm install --omit=dev && npm cache clean --force
COPY . .

# Las imágenes subidas viven en un volumen (ver docker-compose.yml), nunca
# dentro de la imagen.
RUN mkdir -p uploads/habitaciones/360 uploads/temp

ENV NODE_ENV=production \
    PYTHON_PATH=python3

CMD ["node", "app.js"]
