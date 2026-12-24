import type { ImageMetadata } from 'astro'
import avatar from '../../assets/avatar.png'
import browser from '../../assets/browser.png'
import mac from '../../assets/icon.png'
import terminal from '../../assets/terminal.png'
import voice from '../../assets/voice.png'

type Label = { de: string; en: string }
interface Group {
  name: string | Label
  /** The picture of the app or the name of a drawn icon. */
  icon: ImageMetadata | 'terminal' | 'book'
  /** Every chapter with its short name inside the group. A single chapter needs none. */
  chapters: Record<string, Label | undefined>
}

const start = { de: 'Erste Schritte', en: 'Get started' }

/** The order and the names of all chapters in the documentation. */
export const outline: Group[] = [
  {
    name: 'HyprMac',
    icon: mac,
    chapters: {
      'GettingStarted.md': start,
      'Lua.md': { de: 'Lua-Konfiguration', en: 'Lua configuration' },
      'Workspaces.md': { de: 'Workspaces und Layouts', en: 'Workspaces and layouts' },
    },
  },
  {
    name: 'HyprBrowser',
    icon: browser,
    chapters: {
      'BrowserGettingStarted.md': start,
      'BrowserInteraction.md': { de: 'Bedienung', en: 'Usage' },
      'T3Client.md': { de: 'T3 Code', en: 'T3 Code' },
      'HyprBrowser.md': { de: 'Aufbau', en: 'Structure' },
    },
  },
  {
    name: 'HyprTerm',
    icon: terminal,
    chapters: {
      'HyprTerm.md': { de: 'Terminal', en: 'Terminal' },
      'HyprTermShaders.md': { de: 'Shader-Katalog', en: 'Shader reference' },
    },
  },
  { name: 'HyprVoice', icon: voice, chapters: { 'HyprVoice.md': undefined } },
  {
    name: 'HyprAvatar',
    icon: avatar,
    chapters: {
      'HyprAvatar.md': { de: 'Bühne', en: 'Stage' },
      'AvatarTalks.md': { de: 'Vorträge', en: 'Talks' },
      'AvatarAddons.md': { de: 'Add-ons bauen', en: 'Build add-ons' },
    },
  },
  {
    name: { de: 'CLI-Tools', en: 'CLI tools' },
    icon: 'terminal',
    chapters: {
      'Control.md': { de: 'hyprmacctl und MCP', en: 'hyprmacctl and MCP' },
      'HyprKeepr.md': { de: 'HyprKeepr', en: 'HyprKeepr' },
    },
  },
  {
    name: { de: 'Technik', en: 'Internals' },
    icon: 'book',
    chapters: {
      'Architecture.md': { de: 'Systemaufbau', en: 'System architecture' },
      'Synchronization.md': { de: 'Fenstersynchronisation', en: 'Window synchronization' },
      'Persistence.md': { de: 'Persistenz', en: 'Persistence' },
      'Animations.md': { de: 'Animationen', en: 'Animations' },
      'Development.md': { de: 'Entwicklung', en: 'Development' },
      'ThreeDisplayTest.md': { de: 'Test mit drei Monitoren', en: 'Three-display test' },
    },
  },
]

/** The icon of the app a chapter belongs to. Groups with a drawn icon use the one of HyprMac. */
export function guideIcon(file: string) {
  const { icon } = outline.find(({ chapters }) => file in chapters)!
  return typeof icon === 'string' ? mac : icon
}
