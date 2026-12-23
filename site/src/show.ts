import german from '../../assets/avatar-stage.jpg'
import english from '../../assets/avatar-stage-en.jpg'

/** What the homepages tell about the stage of HyprAvatar. Every point leads to its part of the guides. */
const de = {
  picture: german,
  alt: 'Axo, ein Axolotl im Hoodie, zeigt im Holodeck auf ein Liniendiagramm',
  title: 'Axo trägt für dich vor',
  intro:
    'HyprAvatar stellt eine 3D-Figur auf eine Bühne. Du oder dein Agent steuern sie per CLI, MCP oder Lua.',
  points: [
    {
      name: 'Vorträge',
      text: 'aus PDF oder Markdown, auf Wunsch mit Stimme über Google Cloud',
      guide: 'AvatarTalks.md#vorträge',
    },
    {
      name: 'Hinweise',
      text: 'aus Skripten und von deinen AI Agents',
      guide: 'HyprAvatar.md#hinweise',
    },
    {
      name: 'Filme',
      text: 'speichern einen Vortrag als MP4 oder PDF',
      guide: 'AvatarTalks.md#film',
    },
    {
      name: 'Add-ons',
      text: 'mit eigenen Figuren, Räumen, Requisiten und Firmendesigns',
      guide: 'HyprAvatar.md#add-ons',
    },
  ],
  build: 'HyprAvatar bauen',
  buildGuide: 'HyprAvatar.md#bauen-und-starten',
  note: 'HyprAvatar ist noch nicht in der DMG.',
}

const en: typeof de = {
  picture: english,
  alt: 'Axo, an axolotl in a hoodie, points at a line chart in the holodeck',
  title: 'Axo gives your talk',
  intro:
    'HyprAvatar puts a 3D figure on a stage. You or your agent control it through the CLI, MCP or Lua.',
  points: [
    {
      name: 'Talks',
      text: 'from a PDF or Markdown, with an optional Google Cloud voice',
      guide: 'AvatarTalks.md#talks',
    },
    { name: 'Notices', text: 'from scripts and your AI agents', guide: 'HyprAvatar.md#notices' },
    { name: 'Films', text: 'that save a talk as an MP4 or PDF', guide: 'AvatarTalks.md#film' },
    {
      name: 'Add-ons',
      text: 'with your own figures, rooms, props and company designs',
      guide: 'HyprAvatar.md#add-ons',
    },
  ],
  build: 'Build HyprAvatar',
  buildGuide: 'HyprAvatar.md#build-and-launch',
  note: 'HyprAvatar is not in the DMG yet.',
}

export const show = { de, en }
