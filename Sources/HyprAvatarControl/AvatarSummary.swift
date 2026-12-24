extension AvatarCommand {
  /// Shown in the command line help and to MCP clients.
  var summary: String {
    switch self {
    case .status:
      "Read the scene, the figure, the design, the display, the camera, available lights and errors"
    case .setScene: "Change ambient light, backdrop and spotlights in one step"
    case .resetScene:
      "Clear the stage and return to the configured scene, light, camera and design. The display, a talk and notices close too."
    case .light: "Replace the light by a named mood. avatar.status lists the available names."
    case .gesture: "Play a gesture once"
    case .mood:
      "Give the figure a lasting mood that its face and posture show, also while it speaks. neutral ends it."
    case .say:
      "Let the figure say something. It moves its mouth and hands and the words appear as subtitles. With a voice it speaks aloud, avatar.status tells whether it hasKey. The reply tells how many seconds it takes. A new text replaces the last one. Directions such as [whispering] before a sentence and sounds such as <sigh> change how a Gemini voice speaks and do not appear in the subtitles, avatar.voice.list explains them."
    case .silence: "Stop the figure in the middle of its speech"
    case .microphone:
      "Let the figure move its lips to the voice that the microphone of this Mac hears, until it is turned off. The user speaks through the figure, so turn it on only when the user asks for it. The sound is neither recorded nor sent. macOS asks the user the first time. The reply tells whether it is on, and a notice appears if there is no microphone or no permission."
    case .listVoices:
      "Read the models, voices and languages for the figure and how to direct the manner of speaking"
    case .setVoice:
      "Choose the model, the voice, the language and the usual style of speaking. Omitted values stay. It lasts until avatar.scene.reset or until the voice in the configuration changes. avatar.voice.list names the choices. Everything is spoken anew, which costs the user money again."
    case .askForVoiceKey:
      "Ask the user on the Mac for the Google key that the chosen model of the voice needs. The key stays in the keychain and never belongs in a command or a chat."
    case .effect:
      "Play a show effect once: confetti, fireworks, sparkle around the figure, a pulse through the grid, searching spotlights, falling snow or a beam of light in which the figure goes and comes back"
    case .move:
      "Walk to a mark in metres, +x right and +z towards the audience. avatar.addon.list tells the space of each room."
    case .turn: "Turn the figure in degrees. 0 faces the audience, 90 faces right."
    case .camera:
      "Choose a framing. auto holds the figure, the display and all props. The others, also wide, follow only the figure and cut off the display."
    case .setPhoto:
      "Show a photo or a looping movie from this Mac behind the scene. It builds up behind a holodeck grid and covers the backdrop colour."
    case .removePhoto: "Take the photo away and return to the backdrop behind it"
    case .setDisplay:
      "Show a picture, a movie or a card on the glass display beside the figure, or point at a detail of it. A card is drawn from text and values: lists, charts with bars, lines, shares, a funnel, a waterfall, a heatmap or a scatter plot, dashboards, tables, flowcharts, calls between systems, project plans, timelines, code and more. To report on work, use board for who has to act, matrix for what has been checked, changes for measurements before and after, and decisions for open questions."
    case .removeDisplay: "Close the display"
    case .openDeck:
      "Start a talk from slides, a PDF or a Markdown file. The reply names the slide and its notes, avatar.deck.go turns the pages. problems lists commands of slides that will not work, seconds is the length with autoplay, after which the talk ends by itself. Without autoplay, end it with avatar.deck.close."
    case .goDeck:
      "Show the next, previous, first or last slide or the one with this number. next first reveals the entries of a card, play and pause control autoplay. The reply holds the notes to speak and, while a card reveals its entries, step and steps. last tells that nothing follows."
    case .closeDeck:
      "End the talk and close the display, also a card from before the talk. What the slides changed on the stage is undone. Your own changes during the talk stay, so put everything that belongs to the talk into commands of its slides."
    case .exportFilm:
      "Export a whole talk in the background: as an MP4 film with sound, or as a PDF with its slides if file ends in .pdf. A PDF has one page per slide with the complete card, without the figure and the room, and its text can be searched. The reply comes at once with the seconds of the film or the pages of the PDF, and problems lists commands of slides that will not work. With check it does no more than that. avatar.status shows film with its state, progress and file. A talk that has ended is no longer open, so pass its deck again."
    case .cancelFilm: "Stop the export of a film or PDF and remove the unfinished file"
    case .setNotice:
      "Notify the user with a message that floats in front of the stage, also with progress. The figure glances at it. \(Notice.limit) fit on the stage. A further one pushes out the oldest, errors go last."
    case .removeNotice: "Take a notice away before its time is over"
    case .use:
      "Show an installed figure, room or design by its ID. A design gives all cards the colours, the logo and the fonts of a company until another one follows. axo, construct and hologram are the built-in ones, hologram ends a design."
    case .listProps:
      "Read which props are available, what each one is for and how to call its functions"
    case .setProp:
      "Place an installed prop or move one that is already on the stage. Without x and z a new prop finds a free spot beside the figure and makes way for the display. avatar.status lists overlaps, for example after your own positions."
    case .removeProp: "Take a prop off the stage"
    case .callProp:
      "Call a function of a prop. avatar.prop.list describes them. Omitted values keep their last setting."
    case .listAddons:
      "Read the installed figures, rooms, props and designs, how to call the functions of figures and rooms, and with space where the figure can stand in a room"
    case .callAddon:
      "Call a function of the figure or room on the stage. avatar.addon.list describes them. Omitted values keep their last setting."
    case .installAddon:
      "Install or update an add-on from a local folder. The user confirms a new one on the Mac. A design for the cards of a company holds no code and needs no confirmation. It consists of addon.json with colours, background and fonts, and a logo. "
        + "Guide: https://frankhildebrandt.github.io/hyprmac/en/agents/avatar-addons.md"
    case .removeAddon: "Uninstall an add-on and take it off the stage"
    case .picture:
      "Save the current picture of the stage as PNG and return its path. It replaces the last one. Wait two seconds after a change, because everything arrives with an animation."
    case .activate: "Show the stage window and bring HyprAvatar to the front"
    case .console:
      "Open or close the director's console, a window of its own beside the stage. There the user sees the notes and the next slide and directs the talk, the figure, the light and the props by hand. on also brings an open one to the front. It never appears in the picture of the stage or in a film."
    case .reload: "Reload the personal HyprAvatar Lua configuration"
    case .quit: "Quit HyprAvatar"
    }
  }
}
