extension AvatarCommand {
  /// Shown in the command line help and to MCP clients.
  var summary: String {
    switch self {
    case .status:
      "Read the stage before making changes. Check the scene, figure, room (place), props, "
        + "current design, display, camera, notices, available lights and errors. Discover "
        + "installed add-ons with avatar.addon.list and prop controls with avatar.prop.list."
    case .setScene:
      "Adjust ambient light, backdrop and individual spotlights together in the current room. "
        + "Use avatar.light for a preset, avatar.mood for the figure's expression and avatar.use to switch rooms."
    case .resetScene:
      "Clear the stage and return to the configured scene, light, camera and design. The display, a talk and notices close too."
    case .light:
      """
      Replace the stage lighting with a named preset. Defaults include holodeck for a grid \
      with blue rim light, day for even white light, studio for soft light on pale blue, \
      evening for a warm sunset, stage for warm and blue spotlights and night for dim blue \
      moonlight. Lua can add or redefine presets. Check avatar.status for names. For a room's \
      own lamps check avatar.addon.list.
      """
    case .gesture:
      "Play a standard gesture once, e.g. wave to greet or nod to agree. For custom moves, "
        + "check the active figure's functions in avatar.addon.list and use avatar.addon.call."
    case .mood:
      "Set the figure's lasting expression and posture, even during speech. Use serious for a solemn "
        + "delivery and neutral to clear it. For stage lighting use avatar.light."
    case .say:
      "Let the figure say something. It moves its mouth and hands and the words appear as subtitles. With a voice it speaks aloud, avatar.status tells whether it hasKey. The reply tells how many seconds it takes. A new text replaces the last one. Directions such as [whispering] before a sentence and sounds such as <sigh> change how a Gemini voice, an own voice or Eleven v4 speaks and do not appear in the subtitles, avatar.voice.list explains them."
    case .silence: "Stop the figure in the middle of its speech"
    case .microphone:
      "Let the figure move its lips to the voice that the microphone of this Mac hears, until it is turned off. The user speaks through the figure, so turn it on only when the user asks for it. The sound is neither recorded nor sent. macOS asks the user the first time. The reply tells whether it is on, and a notice appears if there is no microphone or no permission."
    case .mirror:
      "Let the figure do what the user does in front of the camera, like in a mirror: head, blinking and smile. It lasts until it is turned off. BetterCam has to run and turns the camera on for that time, so turn it on only when the user asks for it. BetterCam sends numbers and no picture. The first second is the usual posture, so the user should look straight ahead. Arms, gestures and lips stay with the figure, avatar.microphone moves the lips. The reply tells whether it is on, and a notice appears if there is no camera."
    case .listVoices:
      "Read the models, voices and languages for the figure and how to direct the manner of speaking. ownVoices are those that the user has saved in ChatGPT, elevenLabsVoices those in the ElevenLabs account of the user."
    case .setVoice:
      "Give a figure its voice: the model, the speaker, the language and the usual style of speaking. Omitted values stay. Every figure keeps its own voice, also when a talk changes the figure with avatar.use. It lasts until avatar.scene.reset or until the voice in the configuration changes. avatar.voice.list names the choices and who speaks how. Everything is spoken anew, which costs the user money again."
    case .createVoice:
      "Create a new voice from a description and save it in the user's ChatGPT account, for example to give a figure its own character. HyprAvatar cannot delete it again, so ask the user before every new voice. It takes up to a minute. Then a notice appears and the figure that was on the stage speaks with it. After an error look at avatar.voice.list first and never just repeat the command. Needs Codex on this Mac and a paid ChatGPT plan."
    case .askForVoiceKey:
      "Ask the user on the Mac for the key that the chosen model of the voice needs. The key stays in the keychain and never belongs in a command or a chat."
    case .connectVoices:
      "Ask the user on the Mac for the key of this service, also before the figure speaks with it. A key for elevenlabs brings the voices of the account into avatar.voice.list. Never pass the key itself."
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
      """
      On the display, use display.file for an image or movie or \
      display.card for text and values. Use title for a headline or text for a quote. Pick at \
      most one of items for lists, number for one result, tiles for several KPIs, steps for \
      task states, board for who has to act, matrix for what has been checked, changes for \
      measurements before and after, decisions for open questions, columns for arguments, \
      table for exact values, code for source lines, timer for a countdown, pictures for \
      comparing images, flow for processes, sequence for calls between systems, song for its \
      sections, timeline for dated events or a project plan, chart for data. Set chart.kind \
      to bars for comparisons, line for trends, ring for shares, waterfall for gains and \
      losses, heatmap for a grid, funnel for retention by stage or scatter for paired values. \
      Add picture for an illustration or qr for a link, not with pictures. Use point for \
      details, focus to point at entries, shown to reveal more. For background progress use \
      avatar.notice.set.
      """
    case .removeDisplay: "Close the display"
    case .openDeck:
      """
      Start a talk from slides, PDF, Markdown or JSON. A slide shows a file or \
      card, goes on with the display of the previous one or only directs the stage. On entry, \
      it can start speech (say), a gesture, an effect and up to \(SlideCommands.limit) commands. For delays use separate slides \
      with autoplay. Set seconds on a slide to override its timing, even during speech. \
      The reply identifies the slide and includes any notes. Check problems for commands \
      that cannot run. With autoplay, seconds gives the planned duration and the talk \
      closes automatically unless looping. avatar.deck.go turns the pages. End a manual \
      talk with avatar.deck.close.
      """
    case .goDeck:
      "Show the next, previous, first or last slide or the one with this number. next first reveals the entries of a card, play and pause control autoplay. The reply holds the notes to speak and, while a card reveals its entries, step and steps. last tells that nothing follows."
    case .closeDeck:
      "End the talk and close the display, also a card from before the talk. What the slides changed on the stage is undone. Your own changes during the talk stay, so put everything that belongs to the talk into commands of its slides."
    case .exportFilm:
      "Export a whole talk in the background: as an MP4 film with sound, or as a PDF with its slides if file ends in .pdf. A PDF has one page per slide with the complete card, without the figure and the room, and its text can be searched. The reply comes at once with the seconds of the film or the pages of the PDF, and problems lists commands of slides that will not work. With check it does no more than that. avatar.status shows film with its state, progress and file. A talk that has ended is no longer open, so pass its deck again."
    case .cancelFilm: "Stop the export of a film or PDF and remove the unfinished file"
    case .setNotice:
      "Float a message in front of the stage without replacing the slide. The figure glances at it. "
        + "For a background job send a title and progress from 0 to 1 (0.75 for 75%). "
        + "Use the same id to update it. Up to \(Notice.limit) notices fit. A new one displaces the oldest, errors last."
    case .removeNotice: "Take a notice away before its time is over"
    case .recap:
      "Tell what has happened in the watched project within a day, as a short talk that plays and ends by itself. It needs avatar.watch. The figure only says neutral sentences, the titles stand on the display."
    case .watch:
      "Watch a project of the Lua configuration without any further help. The display shows its pull requests on GitHub and its tickets in Jira in lanes that say who has to act, asks again every minute and tells how old its news is. The figure points at a build that has just failed and at a new review. off ends it. avatar.status lists the names in watches and the running one in watch. Your own display or talk goes first, the wall returns afterwards."
    case .use:
      """
      Choose an installed figure, room or company design by ID from avatar.addon.list. \
      The default figure is axo, a built-in axolotl in a hoodie. A room may set its own \
      lighting and limit movement. Choose construct for the built-in empty stage. It keeps \
      props and lighting. Place objects with avatar.prop.set. A design applies the company's \
      colours, logo and fonts to all cards until you switch designs. The built-in hologram \
      restores the default look.
      """
    case .listProps:
      "Find built-in and installed props by purpose. For a writable board or a gauge, check the available "
        + "functions, parameters and units before choosing one. Place it with avatar.prop.set. "
        + "onStage lists instance IDs to use with avatar.prop.call."
    case .setProp:
      "Place a prop or move one that is already on the stage. Without x and z a new prop finds a free spot beside the figure and makes way for the display. avatar.status lists overlaps, for example after your own positions."
    case .removeProp: "Take a prop off the stage"
    case .callProp:
      "Call a function on a placed prop using its instance ID. See avatar.prop.list for functions "
        + "and accepted values. Omitted values keep their last setting."
    case .listAddons:
      "Find installed figures, rooms, props and company designs by purpose and ID. "
        + "Check onStage for the active figure, room and design. Select them with avatar.use. "
        + "space tells where the figure can stand in a room. "
        + "For custom movements or lighting, check the functions of the active figure or room "
        + "and call them with avatar.addon.call. For prop controls see avatar.prop.list."
    case .callAddon:
      "Call a function of the active figure or room. Check avatar.addon.list for names and values. "
        + "Depending on the add-on, functions may play a custom gesture, change an idle motion "
        + "or control room lamps. Omitted values keep their last setting."
    case .installAddon:
      "Install or update an add-on from a local folder. The user confirms a new one on the Mac. A design for the cards of a company holds no code and needs no confirmation. It consists of addon.json with colours, background and fonts, and a logo. "
        + "Guide: https://frankhildebrandt.github.io/hyprmac/en/agents/avatar-addons.md"
    case .importTake:
      "Turn a movie of a person into a figure. HyprAvatar cuts the person out of the background on this Mac, which takes up to as long as the movie lasts, and puts whoever is not visible down to the feet behind a desk. The reply names the new addon at once, avatar.status shows take with its state and progress, and a notice tells when it is ready. Then show it with avatar.use. Its functions play, pause and seek control the recording with its sound, subtitles shows or hides the words and look switches between natural and hologram, all with avatar.addon.call. To build slides around it, read avatar.take.transcript and open a talk with take."
    case .readTake:
      "Read what the person says in an imported recording: every sentence with its start and end in seconds. Use it to plan the slides of a talk, then pass the figure as take to avatar.deck.open and quote the words with which each slide appears in at. macOS recognizes the words on this Mac, so names can be misspelled. Quote them as they are written here."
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
