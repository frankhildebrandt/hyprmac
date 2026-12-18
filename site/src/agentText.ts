import guide from './agents.json' with { type: 'json' }

const { cli, mcp } = guide
const help = [cli.executable, ...cli.discovery].join(' ')

const de = {
  tryCommands: 'Befehle ausprobieren',
  format: 'Format der Befehle',
  copy: 'Kopiere den Befehl für dein Terminal.',
  params: 'Verwende das JSON-Objekt als `params` für `tools/call`.',
  consent:
    'Lies zuerst den Status der jeweiligen App. Verwende für ein bestimmtes Fenster die ID aus deren `windows[].id`. Ändere Fenster, Tabs und Tiling nur mit Zustimmung.',
  verify:
    'Prüfe das Ergebnis im Status. Bei HyprMac zeigt `windows[].atTarget`, ob ein Fenster sein Ziel erreicht hat. Bei HyprBrowser enthält `windows` auch geschlossene Sitzungen. Für die Tab-Suche muss das Fenster geöffnet sein (`open`). Suche und öffne T3-Threads nur auf Wunsch über den laufenden lokalen Desktop. Prüfe bei `offline` den Grund (`reason`). Website-Kopplung und MCP-Freigabe sind getrennt. Treffer können vertrauliche Titel und URLs enthalten.',
  commands: 'Browserbefehle',
  reference: 'Control.md#browserbefehle',
  title: 'HyprMac für Agents · CLI und MCP',
  description:
    'Steuere HyprMac und HyprBrowser per CLI oder MCP. Lies den Desktopstatus, öffne benannte Browserfenster und durchsuche Tabs.',
  intro:
    'Mit derselben CLI und demselben MCP-Adapter ordnest du Fenster in HyprMac an und durchsuchst Tabs in HyprBrowser. Beide Apps laufen unabhängig voneinander.',
  terminal: 'CLI im Terminal',
  cli: `Starte nur die App, die du steuern möchtest. Die Beispiele setzen \`${cli.executable}\` im Suchpfad voraus. Im Projekt kannst du \`${cli.buildPath}\` verwenden. \`${help}\` listet alle Befehle auf.`,
  start: 'HyprMac starten',
  build: 'GettingStarted.md#bauen-und-starten',
  desktop:
    '`trusted` zeigt die Freigabe für Bedienungshilfen an. `enabled` zeigt, ob Tiling aktiv ist.',
  browser:
    'Du erhältst Fenster und Profile ohne Seitentitel oder URLs. Ein Browser-Workspace ist ein Profil. Jedes Fenster hat darin seine eigenen Tabs.',
  setup: 'MCP einrichten',
  adapter: `Der Adapter für das Model Context Protocol läuft lokal über \`${mcp.transport}\`. Trage in deinem Client den absoluten Pfad zu \`${cli.executable}\` ein. Hier siehst du einen Beispielpfad.`,
  discovery: `Verbinde nur vertrauenswürdige Clients. Rufe nach der Initialisierung \`${mcp.discovery}\` ab. Ein Aufruf über \`${mcp.method}\` liefert das Ergebnis als JSON-Text in \`${mcp.result}\`.`,
}

const en: typeof de = {
  tryCommands: 'Try the commands',
  format: 'Command format',
  copy: 'Copy the command into your terminal.',
  params: 'Use the JSON object as `params` for `tools/call`.',
  consent:
    'Check the status of the relevant app first. To target a specific window, use its ID from `windows[].id`. Change windows, tabs or tiling only with permission.',
  verify:
    'Check the status again to verify the result. In HyprMac, `windows[].atTarget` tells you whether a window has reached its target. In HyprBrowser, `windows` also includes closed sessions. To search tabs, the window must be open (`open`). Search and open T3 threads only on request through the running local desktop. Check `reason` when `offline`. Website pairing and MCP authorization are separate. Results may contain sensitive titles and URLs.',
  commands: 'Browser commands',
  reference: 'Control.md#browser-commands',
  title: 'HyprMac for agents · CLI and MCP',
  description:
    'Control HyprMac and HyprBrowser with the CLI or MCP. Check desktop status, open named browser windows and search tabs.',
  intro:
    'Use the same CLI and MCP adapter to arrange windows in HyprMac and search tabs in HyprBrowser. The two apps run independently.',
  terminal: 'Using the CLI in Terminal',
  cli: `Start only the app you want to control. The examples assume \`${cli.executable}\` is on your PATH. From the project directory, you can use \`${cli.buildPath}\`. Run \`${help}\` to list all commands.`,
  start: 'Start HyprMac',
  build: 'GettingStarted.md#build-and-launch',
  desktop:
    '`trusted` tells you whether HyprMac has Accessibility permission. `enabled` tells you whether tiling is active.',
  browser:
    'The result lists windows and profiles without page titles or URLs. A browser workspace is a profile. Each window has its own tabs in that profile.',
  setup: 'Set up MCP',
  adapter: `The Model Context Protocol adapter runs locally over \`${mcp.transport}\`. Enter the absolute path to \`${cli.executable}\` in your client. The path below is an example.`,
  discovery: `Connect only clients you trust. After initialization, request \`${mcp.discovery}\`. A call to \`${mcp.method}\` returns the result as JSON text in \`${mcp.result}\`.`,
}

export const agentText = { de, en }
