"""Only Developer ID distribution images subscribe to the official update feeds."""
import plistlib

RELEASES = "https://github.com/frankhildebrandt/hyprmac/releases"
BASE = "de.frankhildebrandt."
ACCOUNT = BASE + "HyprMac.updates"
PUBLIC_KEY = "8+rgGk+hp/dg/1XxH8rutKBp27HXbOXUezWFEMEowtE="


def identifier(name):
    return BASE + name + (".experiment" if name == "HyprTerm" else "")


def settings(name):
    return {
        "SUFeedURL": f"{RELEASES}/latest/download/{name}.xml",
        "SUPublicEDKey": PUBLIC_KEY,
        "SURequireSignedFeed": True,
        "SUSignedFeedFailureExpirationInterval": 0,
        "SURequireFeedBundleIdentifier": True,
        "SUVerifyUpdateBeforeExtraction": True,
        "SUEnableAutomaticChecks": False,
        "SUScheduledCheckInterval": 86400,
        "SUAllowsAutomaticUpdates": False,
        "SUAutomaticallyUpdate": False,
        "SUSendProfileInfo": False,
    }


def configure(app):
    path = app / "Contents/Info.plist"
    info = plistlib.loads(path.read_bytes())
    info.update(settings(app.stem))
    path.write_bytes(plistlib.dumps(info, fmt=plistlib.FMT_BINARY))


def validate(app, release):
    info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
    if info.get("CFBundleIdentifier") != identifier(app.stem):
        raise SystemExit(f"Unexpected bundle identifier in {app.name}.")
    expected = settings(app.stem) if release else {}
    values = {key: info[key] for key in settings(app.stem) if key in info}
    if values != expected:
        raise SystemExit(f"Unexpected update configuration in {app.name}.")


def code(app):
    """Sign the pinned Sparkle distribution from its innermost executables out."""
    framework = app / "Contents/Frameworks/Sparkle.framework"
    version = framework / "Versions/B"
    services = version / "XPCServices"
    yield services / "Downloader.xpc", "org.sparkle-project.DownloaderService"
    yield services / "Installer.xpc", "org.sparkle-project.InstallerLauncher"
    yield version / "Autoupdate", "org.sparkle-project.Sparkle.Autoupdate"
    yield version / "Updater.app", "org.sparkle-project.Sparkle.Updater"
    yield framework, "org.sparkle-project.Sparkle"
