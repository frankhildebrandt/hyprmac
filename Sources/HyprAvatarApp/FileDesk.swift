import HyprAvatarControl

/// The own copies of all files that a command can bring to the stage.
struct FileDesk: Sendable {
  let photos: PictureIntake
  let slides: PictureIntake

  init(_ environment: AvatarEnvironment) {
    photos = PictureIntake(PictureStore(environment.root, .photos))
    slides = PictureIntake(PictureStore(environment.root, .slides))
  }

  /// Everything that takes time before a command can run. The result is the command to execute.
  func prepare(_ args: [String], patience: Duration = .seconds(4)) throws -> [String] {
    let args = try TalkFile.expanded(args)
    if let document = AvatarCommand.document(args) {
      try slides.prepare([document], patience: patience, read: slides.store.takePages)
    } else {
      let intake = args.first == AvatarCommand.setPhoto.rawValue ? photos : slides
      try intake.prepare(AvatarCommand.files(args), patience: patience) {
        [try intake.store.take($0)]
      }
    }
    return args
  }
}
