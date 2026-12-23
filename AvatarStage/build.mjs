/** Bundle the stage into the folder that ships inside HyprAvatar.app. */
import { cp, mkdir, rm } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
import { build } from 'esbuild'

const here = new URL('.', import.meta.url)
const output = new URL(process.argv[2] ? 'file://' + process.argv[2] + '/' : '../.build/avatar-stage/', here)

await rm(output, { recursive: true, force: true })
await mkdir(output, { recursive: true })
await build({
  entryPoints: [fileURLToPath(new URL('src/main.mjs', here))],
  outfile: fileURLToPath(new URL('stage.js', output)),
  bundle: true, format: 'iife', minify: true, target: 'safari26',
})
for (const file of ['index.html', 'stage.css']) await cp(new URL(file, here), new URL(file, output))
await cp(new URL('node_modules/three/LICENSE', here), new URL('Three.txt', output))
