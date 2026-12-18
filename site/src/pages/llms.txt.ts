import type { APIRoute } from 'astro'
import guide from '../agents.json'
import { agents, docs, home, projectLink } from '../links'

export const GET: APIRoute = ({ site }) => {
  const { cli, mcp, platform, instructions, examples } = guide
  const lines = [
    '# HyprMac',
    '',
    '> Lokaler Tiling Window Manager für ' + platform,
    '',
    '## Einstieg',
    '',
    '- [Anleitung für Agents](' + new URL(agents, site) + ')',
    '- [Maschinenlesbare Anleitung](' + new URL(home + 'agents.json', site) + ')',
    '- [Einrichtung](' + new URL(docs, site) + ')',
    '- [Lua-Konfiguration](' + new URL(projectLink('Lua.md'), site) + ')',
    '- [Command API](' + new URL(docs + 'control/', site) + ')',
    '',
    '## Steuerung',
    '',
    'CLI mit ' +
      [cli.executable, ...cli.discovery].join(' ') +
      ' erkunden. Lokaler Build unter ' +
      cli.buildPath +
      '.',
    'MCP über ' + mcp.transport + ' mit ' + [mcp.command, ...mcp.args].join(' ') + ' starten.',
    'Nach der Initialisierung ' +
      mcp.discovery +
      ' abfragen. Die MCP-Beispiele sind params für ' +
      mcp.method +
      '.',
    'Das Ergebnis ist JSON in ' + mcp.result + '.',
    '',
    ...instructions.map((line, index) => index + 1 + '. ' + line),
    '',
    '## Beispiele',
    ...examples.flatMap(({ title, readOnly, cli: args, mcp: tool }) => [
      '',
      '### ' + title + (readOnly ? ' (nur lesen)' : ' (ändert den Desktop)'),
      '',
      '- CLI `' + [cli.executable, ...args].join(' ') + '`',
      '- MCP `' + JSON.stringify(tool) + '`',
    ]),
    '',
  ]
  return new Response(lines.join('\n'))
}
