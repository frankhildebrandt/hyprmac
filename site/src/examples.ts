import guide from './agents.json'
import type { Language } from './links'

const english: Record<string, string> = {
  'Diktatstatus von HyprVoice lesen': 'Read HyprVoice dictation status',
  'Bühnenstatus von HyprAvatar lesen': 'Read HyprAvatar stage status',
  'Axo winken lassen': 'Let Axo wave',
  'Karte mit einer Zahl neben der Figur zeigen': 'Show a card with a number beside the figure',
  'Hinweis mit Fortschritt einblenden': 'Show a notice with progress',
  'Vortrag aus einer Markdown-Datei öffnen': 'Open a talk from a Markdown file',
  'Zur nächsten Folie blättern': 'Go to the next slide',
  'Licht dimmen und einen warmen Scheinwerfer setzen': 'Dim the light and add a warm spotlight',
  'Verfügbare Requisiten mit ihren Funktionen lesen': 'Read available props and their functions',
  'Glücksrad rechts neben die Figur stellen': 'Place the lucky wheel to the right of the figure',
  'Glücksrad mit fünf Gerichten befüllen': 'Fill the lucky wheel with five meals',
  'Ein Gericht auslosen und Feldnummer und Text erhalten':
    'Draw a meal and get its field number and text',
  'Nach vier Sekunden das Glücksrad auf Feld 3 drehen':
    'After four seconds, spin the lucky wheel to field 3',
  'Desktopstatus lesen': 'Read desktop status',
  'Ereignisse seit dem Start lesen': 'Read events since startup',
  'Tiling einschalten': 'Enable tiling',
  'Zum Workspace code wechseln': 'Switch to the code workspace',
  'Master-Layout wählen': 'Select the Master layout',
  'Fokussiertes Fenster aus dem Raster lösen': 'Float the focused window',
  'Laufende HyprTerm-Sitzungen auflisten': 'List running HyprTerm sessions',
  'Browserfenster und Profile abfragen': 'List browser windows and profiles',
  'Browserfenster Docs öffnen oder fokussieren': 'Open or focus the Docs browser window',
  'Tabs im Fenster Docs nach swift durchsuchen': 'Search tabs in Docs for swift',
  'Ausgewählten Tab im Profil von Docs anheften':
    'Pin the selected tab in the current Docs profile',
  'Ausgewählten Tab in allen Profilen von Docs anheften':
    'Pin the selected tab across all Docs profiles',
  'Startadresse, Namen und Icon des ausgewählten Swift-Pins festlegen':
    'Set the start URL, name and icon of the selected Swift pin',
  'Startseite des Pins in einem normalen Tab des Herkunftsprofils öffnen':
    'Open the pin’s start page in a regular tab in its original profile',
  'Ausgewählten Pin in Docs loslösen': 'Unpin the selected pin in Docs',
  'Lokale T3-Threads in Docs nach Titel oder Projekt durchsuchen':
    'Search local T3 threads by title or project in Docs',
  'T3-Thread in Docs in der lokalen Web-App öffnen':
    'Open a thread in the local T3 web app in Docs',
  'T3-Thread als nativen Tab in Docs öffnen': 'Open a T3 thread as a native tab in Docs',
  'Adressleiste für einen neuen Tab in Docs öffnen': 'Show the address bar for a new tab in Docs',
}

const effects = {
  de: {
    read: 'nur lesen',
    browser: 'ändert den Browser',
    avatar: 'ändert die Bühne',
    desktop: 'ändert den Desktop',
  },
  en: {
    read: 'read only',
    browser: 'changes the browser',
    avatar: 'changes the stage',
    desktop: 'changes the desktop',
  },
}

export function examples(lang: Language) {
  return guide.examples.map((example) => {
    const title = lang === 'de' ? example.title : english[example.title]
    if (!title) throw new Error('Missing example translation for ' + example.title)
    const app = example.cli[0]
    const target = app === 'browser' || app === 'avatar' ? app : 'desktop'
    return { ...example, title, effect: effects[lang][example.readOnly ? 'read' : target] }
  })
}
