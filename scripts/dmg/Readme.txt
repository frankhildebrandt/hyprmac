HyprMac · Apple Silicon · macOS 26+

Deutsch

Ziehe die gewünschten Apps in „Applications“ (Programme). Starte sie von dort.
Alle vier enthalten LuaJIT und funktionieren unabhängig voneinander. HyprTerm
ist ein Prototyp. Beende laufende Sitzungen vor einem Update selbst.

Die veröffentlichten Apps suchen beim Start über Sparkle auf GitHub nach
Updates. Im App-Menü oder über das Menüleistensymbol kannst du selbst prüfen
und tägliche Prüfungen einschalten. Du bestätigst jede Installation.
Ein Update ersetzt nur die jeweilige App. Aktualisiere die CLI separat.

Die Vorlagen in „Extras“ sind optional. Kopiere die passende Datei als
config.lua an den jeweiligen Ort. Bewahre vorhandene Einstellungen auf.

    HyprMac       config.lua      ~/.config/hyprmac/config.lua
    HyprBrowser   browser.lua     ~/.config/hyprbrowser/config.lua
    HyprTerm      terminal.lua    ~/.config/hyprterm/config.lua
    HyprVoice     voice.lua       ~/.config/hyprvoice/config.lua

HyprVoice bietet die Vorlage beim Start an. Sprachmodelle sind separat
erhältlich. Für die Kommandozeile kannst du hyprmacctl in ein Verzeichnis
deines PATH kopieren. Der Quellcode, die Anleitungen und die Schritte zum
Selbstbauen stehen unter https://github.com/frankhildebrandt/hyprmac.

English

Drag the apps you want to Applications. Launch them from there. All four
include LuaJIT and run independently. HyprTerm is a prototype. Finish any
running sessions yourself before updating.

Release builds check GitHub for updates at launch using Sparkle. Use the
application menu or menu bar icon to check manually or enable daily checks.
Each installation requires your approval and updates only the current app.
Update the CLI separately.

The examples in Extras are optional. The table above maps each file to its
destination. Keep any existing settings. HyprVoice also offers its template
at first launch. Speech models are available separately. For command-line
access, copy hyprmacctl to a directory on your PATH.

Source code, instructions and build steps
https://github.com/frankhildebrandt/hyprmac
https://github.com/frankhildebrandt/hyprmac/tree/main/site/docs/en
