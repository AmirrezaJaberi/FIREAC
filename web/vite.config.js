// WaterAC by AmirALiZzZ (github.com/AmirALiZzZ) | based on FIREAC (c) Amirreza Jaberi | AGPL-3.0
import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import vue from '@vitejs/plugin-vue'
export default defineConfig({ base: './', plugins: [react(), vue()], define: { 'process.env.NODE_ENV': '"production"' }, build: { outDir: '../ui', emptyOutDir: false, cssCodeSplit: false, rollupOptions: { output: { entryFileNames: 'js/app.js', assetFileNames: 'css/[name][extname]' } } } })
