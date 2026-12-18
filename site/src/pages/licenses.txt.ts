import slop3 from '../../node_modules/slop3.js/LICENSE?raw'
import geist from '../../node_modules/@fontsource-variable/geist/LICENSE?raw'
import mono from '../../node_modules/@fontsource-variable/geist-mono/LICENSE?raw'
import unbounded from '../../node_modules/@fontsource-variable/unbounded/LICENSE?raw'

export function GET() {
  const notices = ['slop3.js', slop3, 'Geist', geist, 'Geist Mono', mono, 'Unbounded', unbounded]
  return new Response(notices.join('\n\n'))
}
