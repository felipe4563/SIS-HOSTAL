import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import tailwindcss from '@tailwindcss/vite'
import { VitePWA } from 'vite-plugin-pwa'


export default defineConfig(({ command }) => ({
  // En el build de producción se borran los console.log y console.debug
  // (datos de reservas y pagos no deben verse en la consola del navegador).
  // console.warn y console.error se mantienen para diagnosticar fallos.
  esbuild: command === 'build' ? { pure: ['console.log', 'console.debug'] } : {},
  plugins: [
    tailwindcss(),
    react(),
    VitePWA({
      registerType: 'autoUpdate',
      includeAssets: ['icon-192.svg', 'icon-512.svg'],
      workbox: {
        maximumFileSizeToCacheInBytes: 5 * 1024 * 1024, // 4 MiB
      },
      manifest: {
        name: 'Hostal Suri',
        short_name: 'HostalSuri',
        description: 'Reservas y tour virtual 360 del Hostal Suri',
        theme_color: '#1d4ed8',
        background_color: '#0f172a',
        display: 'standalone',
        start_url: '/',
        scope: '/',
        icons: [
          {
            src: '/icon-192.svg',
            sizes: '192x192',
            type: 'image/svg+xml',
            purpose: 'any',
          },
          {
            src: '/icon-512.svg',
            sizes: '512x512',
            type: 'image/svg+xml',
            purpose: 'any maskable',
          },
        ],
      },
    }),
  ],
  build: {
    rollupOptions: {
      output: {
        manualChunks: {
          'vendor-react':  ['react', 'react-dom', 'react-router-dom'],
          'vendor-ui':     ['react-hot-toast', '@casl/ability', '@casl/react'],
          'vendor-pdf':    ['html2canvas', 'jspdf'],
        },
      },
    },
  },
  server: {
    host: true,
    port: 5173,
    strictPort: true,
  },
  preview: {
    host: true,
    port: 4173,
    strictPort: true,
  },
}))
