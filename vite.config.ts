/// <reference types="vitest/config" />
import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import tailwindcss from '@tailwindcss/vite'

// Node 25+ defines its own global localStorage, which is undefined without
// --localstorage-file and keeps Vitest from exposing jsdom's. Turn it off in
// the test workers, only where this Node version knows the flag.
const noWebStorage = '--no-experimental-webstorage'
const testExecArgv = process.allowedNodeEnvironmentFlags.has(noWebStorage) ? [noWebStorage] : []

// https://vite.dev/config/
export default defineConfig({
  plugins: [react(), tailwindcss()],
  test: {
    environment: 'jsdom',
    globals: true,
    execArgv: testExecArgv,
  },
})
