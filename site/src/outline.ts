import type { ImageMetadata } from 'astro'
import avatar from '../../assets/avatar.png'
import browser from '../../assets/browser.png'
import mac from '../../assets/icon.png'
import terminal from '../../assets/terminal.png'
import voice from '../../assets/voice.png'

type Label = { de: string; en: string }
interface Group {
  name: string | Label
  /** The picture of the app. Groups without one get a drawn icon. */
  app?: ImageMetadata
  /** Every chapter with its short name inside the group. A single chapter needs none. */
  chapters: Record<string, Label | undefined>
}

const start = { de: 'Erste Schritte', en: 'Get started' }

/** The order and the names of all chapters in the documentation. */
export const outline: Group[] = [
  {
    name: 'HyprMac',
    app: mac,
    chapters: {
      'GettingStarted.md': start,
      'Lua.md': { de: 'Lua-Konfiguration', en: 'Lua configuration' },
      'Workspaces.md': { de: 'Workspaces und Layouts', en: 'Workspaces and layouts' },
    },
  },
  {
    name: 'HyprBrowser',
    app: browser,
    chapters: {
      'BrowserGettingStarted.md': start,
      'BrowserInteraction.md': { de: 'Bedienung', en: 'Usage' },
      'T3Client.md': { de: 'T3 Code', en: 'T3 Code' },
      'HyprBrowser.md': { de: 'Aufbau', en: 'Structure' },
    },
  },
  {
    name: 'HyprTerm',
    app: terminal,
    chapters: {
      'HyprTerm.md': { de: 'Terminal', en: 'Terminal' },
      'HyprTermShaders.md': { de: 'Shader-Katalog', en: 'Shader reference' },
    },
  },
  { name: 'HyprVoice', app: voice, chapters: { 'HyprVoice.md': undefined } },
  {
    name: 'HyprAvatar',
    app: avatar,
    chapters: {
      'HyprAvatar.md': { de: 'Bühne', en: 'Stage' },
      'AvatarTalks.md': { de: 'Vorträge', en: 'Talks' },
      'AvatarAddons.md': { de: 'Add-ons bauen', en: 'Build add-ons' },
    },
  },
  { name: 'HyprKeepr', chapters: { 'HyprKeepr.md': undefined } },
  {
    name: { de: 'Steuerung und Technik', en: 'Control and internals' },
    chapters: {
      'Control.md': { de: 'Command API', en: 'Command API' },
      'Architecture.md': { de: 'Systemaufbau', en: 'System architecture' },
      'Synchronization.md': { de: 'Fenstersynchronisation', en: 'Window synchronization' },
      'Persistence.md': { de: 'Persistenz', en: 'Persistence' },
      'Animations.md': { de: 'Animationen', en: 'Animations' },
      'ThreeDisplayTest.md': { de: 'Test mit drei Monitoren', en: 'Three-display test' },
    },
  },
]
