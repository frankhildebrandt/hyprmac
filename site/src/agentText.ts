import guide from './agents.json' with { type: 'json' }

const { cli, mcp } = guide
const help = [cli.executable, ...cli.discovery].join(' ')

const de = {
  tryCommands: 'Befehle ausprobieren',
  format: 'Format der Befehle',
  copy: 'Kopiere den Befehl für dein Terminal.',
  params: 'Verwende das JSON-Objekt als `params` für `tools/call`.',
  consent:
    'Lies zuerst den Status oder die Sitzungsliste. Nutze für Fenster `windows[].id` und für Terminals `sessions[].id`. Ändere Fenster, Tabs und Sitzungen nur mit Zustimmung.',
  verify:
    'Prüfe das Ergebnis im Status. Bei HyprMac zeigt `windows[].atTarget`, ob ein Fenster sein Ziel erreicht hat. Bei HyprBrowser enthält `windows` auch geschlossene Sitzungen. Für die Tab-Suche muss das Fenster geöffnet sein (`open`). Suche und öffne T3-Threads nur auf Wunsch über den laufenden lokalen Desktop. Prüfe bei `offline` den Grund (`reason`). Website-Kopplung und MCP-Freigabe sind getrennt. Treffer können vertrauliche Titel und URLs enthalten.',
  commands: 'Browserbefehle',
  reference: 'Control.md#browserbefehle',
  title: 'HyprMac für Agents · CLI und MCP',
  description: 'Steuere HyprMac, HyprBrowser, HyprTerm, HyprVoice und HyprAvatar per CLI oder MCP.',
  intro:
    'HyprMac, HyprBrowser, HyprTerm, HyprVoice und HyprAvatar laufen unabhängig. Mit einer CLI und einem MCP-Adapter kannst du Fenster anordnen, Tabs durchsuchen, Terminalsitzungen auflisten, den Diktatstatus prüfen und eine Figur vortragen lassen.',
  terminal: 'CLI im Terminal',
  cli: `Starte nur die App, die du steuern möchtest. Die Beispiele setzen \`${cli.executable}\` im Suchpfad voraus. Im Projekt kannst du \`${cli.buildPath}\` verwenden. \`${help}\` listet alle Befehle auf.`,
  start: 'HyprMac starten',
  build: 'GettingStarted.md#bauen-und-starten',
  desktop:
    '`trusted` zeigt die Freigabe für Bedienungshilfen an. `enabled` zeigt, ob Tiling aktiv ist.',
  browser:
    'Du erhältst Fenster und Profile ohne Seitentitel oder URLs. Ein Browser-Workspace ist ein Profil. Jedes Fenster hat darin seine eigenen Tabs.',
  startVoice: 'HyprVoice einrichten',
  voice:
    'Der Status enthält weder Ton noch Text oder Ziel-App. Starten, Einfügen und Kopieren benötigen eine Bestätigung am Mac.',
  startTerminal: 'HyprTerm starten',
  sessions:
    'Die laufende App unter `/Applications/HyprTerm.app` liefert nur ID, Nummer und Zustand. Die Liste enthält auch Sitzungen im Hintergrund. Terminalinhalte bleiben privat.',
  startAvatar: 'HyprAvatar bauen und starten',
  avatar:
    'Der Status nennt Szene, Figur, Kamera und den Stand eines Vortrags oder Films. HyprAvatar gibt es bisher nur als eigenen Build.',
  stage: 'Vortragen und benachrichtigen',
  talk: 'HyprAvatar zeigt eine Figur auf einer Bühne. `avatar_deck_open` öffnet einen Vortrag aus einem PDF, einer Markdown-Datei oder eigenen Folien. `avatar_display_set` zeigt ein Bild oder eine Karte mit Text, Zahlen und Diagrammen. `avatar_notice_set` blendet einen Hinweis ein, `avatar_film_export` speichert den Vortrag als MP4 oder seine Folien als PDF.',
  talkGuide: 'Vorträge mit HyprAvatar',
  talks: 'AvatarTalks.md#vorträge',
  props:
    'Requisiten haben eigene Funktionen. Die Liste nennt zu jeder einen kurzen Prompt, ihre Funktionen und deren Werte. Stelle sie mit `avatar_prop_set` auf und benutze sie mit `avatar_prop_call`.',
  addons:
    'Du kannst selbst Requisiten mit Funktionen, Figuren und Räume bauen. Die Anleitung zeigt Aufbau, Schnittstelle und geprüfte Beispiele. Ein neues Add-on bestätigt der Benutzer am Mac.',
  addonGuide: 'Add-ons für HyprAvatar bauen',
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
    'Check the status or session list first. Use `windows[].id` for windows and `sessions[].id` for terminals. Change windows, tabs or sessions only with permission.',
  verify:
    'Check the status again to verify the result. In HyprMac, `windows[].atTarget` tells you whether a window has reached its target. In HyprBrowser, `windows` also includes closed sessions. To search tabs, the window must be open (`open`). Search and open T3 threads only on request through the running local desktop. Check `reason` when `offline`. Website pairing and MCP authorization are separate. Results may contain sensitive titles and URLs.',
  commands: 'Browser commands',
  reference: 'Control.md#browser-commands',
  title: 'HyprMac for agents · CLI and MCP',
  description:
    'Control HyprMac, HyprBrowser, HyprTerm, HyprVoice and HyprAvatar via the CLI or MCP.',
  intro:
    'HyprMac, HyprBrowser, HyprTerm, HyprVoice and HyprAvatar run independently. Use the same CLI and MCP adapter to arrange windows, search tabs, list terminal sessions, check dictation status and let a figure give a talk.',
  terminal: 'Using the CLI in Terminal',
  cli: `Start only the app you want to control. The examples assume \`${cli.executable}\` is on your PATH. From the project directory, you can use \`${cli.buildPath}\`. Run \`${help}\` to list all commands.`,
  start: 'Start HyprMac',
  build: 'GettingStarted.md#build-and-launch',
  desktop:
    '`trusted` tells you whether HyprMac has Accessibility permission. `enabled` tells you whether tiling is active.',
  browser:
    'The result lists windows and profiles without page titles or URLs. A browser workspace is a profile. Each window has its own tabs in that profile.',
  startVoice: 'Set up HyprVoice',
  voice:
    'Status never includes audio, text or the target app. Starting dictation, inserting and copying require confirmation on the Mac.',
  startTerminal: 'Start HyprTerm',
  sessions:
    'The running app at `/Applications/HyprTerm.app` returns only the ID, number and state of each session, including background sessions. Terminal contents stay private.',
  startAvatar: 'Build and start HyprAvatar',
  avatar:
    'Status reports the scene, figure and camera and the state of a talk or film. HyprAvatar is only available as a local build so far.',
  stage: 'Give talks and show notices',
  talk: 'HyprAvatar shows a figure on a stage. `avatar_deck_open` opens a talk from a PDF, a Markdown file or your own slides. `avatar_display_set` shows a picture or a card with text, numbers and charts. `avatar_notice_set` shows a notice and `avatar_film_export` saves the talk as an MP4 or its slides as a PDF.',
  talkGuide: 'Talks with HyprAvatar',
  talks: 'AvatarTalks.md#talks',
  props:
    'Props have functions of their own. The list gives a short prompt for each one, its functions and their values. Place a prop with `avatar_prop_set` and use it with `avatar_prop_call`.',
  addons:
    'You can build props with functions, figures and rooms yourself. The guide explains the structure and the interface with tested examples. The user confirms a new add-on on the Mac.',
  addonGuide: 'Build add-ons for HyprAvatar',
  setup: 'Set up MCP',
  adapter: `The Model Context Protocol adapter runs locally over \`${mcp.transport}\`. Enter the absolute path to \`${cli.executable}\` in your client. The path below is an example.`,
  discovery: `Connect only clients you trust. After initialization, request \`${mcp.discovery}\`. A call to \`${mcp.method}\` returns the result as JSON text in \`${mcp.result}\`.`,
}

export const agentText = { de, en }
