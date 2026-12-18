import { defineConfig } from '@playwright/test'

const baseURL = 'http://127.0.0.1:4337/hyprmac/'

export default defineConfig({
  testDir: './tests',
  use: { baseURL },
  webServer: {
    command: 'npm run preview -- --ignore-lock --host 127.0.0.1 --port 4337',
    url: baseURL,
  },
})
