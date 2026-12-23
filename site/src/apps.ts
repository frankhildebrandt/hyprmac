import mac from '../../assets/icon.png'
import browser from '../../assets/browser.png'
import terminal from '../../assets/terminal.png'
import voice from '../../assets/voice.png'
import avatar from '../../assets/avatar.png'

export const apps = [
  {
    name: 'HyprMac',
    icon: mac,
    guide: 'GettingStarted.md',
    de: { summary: 'Fenstermanager mit dynamischen Layouts', anchor: 'bauen-und-starten' },
    en: { summary: 'Window manager with dynamic tiling', anchor: 'build-and-launch' },
  },
  {
    name: 'HyprBrowser',
    icon: browser,
    guide: 'BrowserGettingStarted.md',
    de: {
      summary: 'WebKit-Browser mit getrennten Profilen',
      anchor: 'installierte-app-oder-eigener-build',
    },
    en: {
      summary: 'WebKit browser with separate profiles',
      anchor: 'installed-app-or-local-build',
    },
  },
  {
    name: 'HyprTerm',
    icon: terminal,
    guide: 'HyprTerm.md',
    de: { summary: 'Terminal mit Hintergrundsitzungen · Prototyp', anchor: 'bauen-und-starten' },
    en: { summary: 'Terminal with background sessions · Prototype', anchor: 'build-and-launch' },
  },
  {
    name: 'HyprVoice',
    icon: voice,
    guide: 'HyprVoice.md',
    de: { summary: 'Systemweit diktieren mit Live-Vorschau', anchor: 'bauen-und-starten' },
    en: { summary: 'System-wide dictation with live preview', anchor: 'build-and-launch' },
  },
  {
    name: 'HyprAvatar',
    icon: avatar,
    guide: 'HyprAvatar.md',
    de: { summary: '3D-Bühne für Vorträge und Hinweise', anchor: 'bauen-und-starten' },
    en: { summary: '3D stage for talks and notices', anchor: 'build-and-launch' },
  },
]

export function guideIcon(file: string) {
  if (file === 'HyprVoice.md') return voice
  if (file === 'HyprAvatar.md') return avatar
  if (file.startsWith('HyprTerm')) return terminal
  if (file.includes('Browser') || file === 'T3Client.md') return browser
  return mac
}
