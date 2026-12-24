import Foundation
import Testing

private func python(_ script: String, arguments: [String] = []) throws -> Data {
  let process = Process()
  let scripts = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().appending(path: "scripts/dmg")
  process.currentDirectoryURL = scripts
  process.executableURL = URL(filePath: "/usr/bin/python3")
  process.arguments = ["-c", script] + arguments
  process.environment = ["PATH": "/usr/bin:/bin"]
  let pipe = Pipe()
  process.standardOutput = pipe
  try process.run()
  let data = pipe.fileHandleForReading.readDataToEndOfFile()
  process.waitUntilExit()
  try #require(process.terminationStatus == 0)
  return data
}

@Test func distributionSubscribesToFourBoundSignedFeedsWithManualInstallation() throws {
  for name in ["HyprMac", "HyprBrowser", "HyprTerm", "HyprVoice"] {
    let data = try python(
      "import json, sys, updates; print(json.dumps(updates.settings(sys.argv[1])))",
      arguments: [name])
    let info = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    let url = "https://github.com/frankhildebrandt/hyprmac/releases/latest/download/\(name).xml"
    #expect(info["SUFeedURL"] as? String == url)
    let key = try #require(info["SUPublicEDKey"] as? String)
    #expect(Data(base64Encoded: key)?.count == 32)
    for option in [
      "SURequireFeedBundleIdentifier", "SURequireSignedFeed",
      "SUVerifyUpdateBeforeExtraction",
    ] {
      #expect(info[option] as? Bool == true)
    }
    for option in [
      "SUEnableAutomaticChecks", "SUAutomaticallyUpdate", "SUAllowsAutomaticUpdates",
      "SUSendProfileInfo",
    ] {
      #expect(info[option] as? Bool == false)
    }
    #expect(info["SUScheduledCheckInterval"] as? Int == 86_400)
    #expect(info["SUSignedFeedFailureExpirationInterval"] as? Int == 0)
  }
}

@Test func aDistributionWithoutAnAppCatalogFailsVerification() throws {
  let data = try python(
    """
    import payload, plistlib, tempfile
    from pathlib import Path
    from unittest.mock import patch
    with tempfile.TemporaryDirectory() as folder, patch('payload.check_code'):
        root = Path(folder)
        (root / 'Applications').symlink_to('/Applications')
        (root / 'Extras').mkdir()
        (root / 'Extras/config.lua').write_text('example')
        app = root / 'HyprMac.app/Contents'
        resources = app / 'Resources'
        resources.mkdir(parents=True)
        info = dict(CFBundleIdentifier=payload.updates.identifier('HyprMac'))
        (app / 'Info.plist').write_bytes(plistlib.dumps(info))
        for item in ['LuaJIT.txt', 'Sparkle.txt']:
            (resources / item).write_text('license')
        payload.APPS = {'HyprMac': 'config'}
        try:
            payload.verify(root, '-')
        except (SystemExit, FileNotFoundError) as error:
            print(error)
    """)
  #expect(String(decoding: data, as: UTF8.self).contains("HyprTools.json"))
}

@Test func updatesUseTheBuildOfTheInstalledAppAndTheExactSignedDiskImage() throws {
  let data = try python(
    """
    import sys, appcast
    info = dict(CFBundleName='HyprTerm', CFBundleShortVersionString='0.1.0',
                CFBundleVersion='7', LSMinimumSystemVersion='26.0',
                CFBundleIdentifier='de.frankhildebrandt.HyprTerm.experiment')
    sys.stdout.buffer.write(appcast.render(info, 'https://example.org/a.dmg', 12345, 'signature'))
    """)
  let document = try XMLDocument(data: data)
  let channel = try #require(document.rootElement()?.elements(forName: "channel").first)
  let ns = "http://www.andymatuschak.org/xml-namespaces/sparkle"
  #expect(
    channel.elements(forLocalName: "bundleIdentifier", uri: ns).first?.stringValue
      == "de.frankhildebrandt.HyprTerm.experiment")
  let item = try #require(channel.elements(forName: "item").first)
  #expect(item.elements(forLocalName: "version", uri: ns).first?.stringValue == "7")
  #expect(item.elements(forLocalName: "shortVersionString", uri: ns).first?.stringValue == "0.1.0")
  #expect(item.elements(forLocalName: "minimumSystemVersion", uri: ns).first?.stringValue == "26.0")
  let file = try #require(item.elements(forName: "enclosure").first)
  #expect(file.attribute(forName: "url")?.stringValue == "https://example.org/a.dmg")
  #expect(file.attribute(forName: "length")?.stringValue == "12345")
  #expect(file.attribute(forLocalName: "edSignature", uri: ns)?.stringValue == "signature")
}

@Test func anUnrelatedUpdateKeyCannotProduceARelease() throws {
  let data = try python(
    """
    import appcast
    from pathlib import Path
    from unittest.mock import patch
    with patch('subprocess.check_output', return_value='wrong-key') as read:
        try:
            appcast.require_key(Path('fake'))
        except SystemExit as error:
            assert read.call_args.args[0][-1] == '-p'
            print(error)
    """)
  #expect(String(decoding: data, as: UTF8.self).contains("Sparkle public key"))
}

@Test func oneStapledImageIsSignedOnceAndEachFeedIsSignedAndVerified() throws {
  let data = try python(
    """
    import appcast, json, plistlib, tempfile
    from pathlib import Path
    from unittest.mock import patch
    with tempfile.TemporaryDirectory() as folder:
        root = Path(folder)
        image = root / 'HyprMac-1.0-arm64.dmg'
        image.write_bytes(b'with-ticket')
        apps = []
        for name in ['HyprMac', 'HyprBrowser', 'HyprTerm', 'HyprVoice']:
            app = root / (name + '.app')
            (app / 'Contents').mkdir(parents=True)
            info = dict(CFBundleName=name, CFBundleShortVersionString='0.5',
                CFBundleVersion='7', LSMinimumSystemVersion='26.0', CFBundleIdentifier='sample.'+name)
            (app / 'Contents/Info.plist').write_bytes(plistlib.dumps(info))
            apps.append(app)
        with patch('subprocess.check_output', return_value='signature') as sign, \
          patch('subprocess.run') as tool:
            feeds = appcast.create(root, apps, image, '1.0')
            if feeds:
                sign.assert_called_once()
                assert sign.call_args.args[0][-2:] == ['-p', image]
                assert len(tool.call_args_list) == 9
                assert tool.call_args_list[0].args[0][-3:] == ['--verify', image, 'signature']
                for index, file in enumerate(feeds):
                    assert tool.call_args_list[1+2*index].args[0][-1] == file
                    assert tool.call_args_list[2+2*index].args[0][-2:] == ['--verify', file]
                    assert 'length="11"' in file.read_text()
                    assert '/download/v1.0/HyprMac-1.0-arm64.dmg' in file.read_text()
                assert all(call.kwargs['check'] for call in tool.call_args_list)
            print(json.dumps([path.name for path in feeds]))
    """)
  let names = try JSONDecoder().decode([String].self, from: data)
  #expect(names == ["HyprMac.xml", "HyprBrowser.xml", "HyprTerm.xml", "HyprVoice.xml"])
}

@Test func aDifferentBundleIdentifierCannotBePublishedUnderTheBrowserFeed() throws {
  let data = try python(
    """
    import plistlib, tempfile, updates
    from pathlib import Path
    with tempfile.TemporaryDirectory() as root:
        app = Path(root) / 'HyprBrowser.app'
        info = app / 'Contents/Info.plist'
        info.parent.mkdir(parents=True)
        info.write_bytes(plistlib.dumps({'CFBundleIdentifier': 'de.frankhildebrandt.HyprVoice'}))
        updates.configure(app)
        try:
            updates.validate(app, True)
        except SystemExit as error:
            print(error)
    """)
  #expect(String(decoding: data, as: UTF8.self).contains("bundle identifier"))
}
