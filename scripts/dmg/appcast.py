"""Generate one signed appcast per app for the same notarized disk image."""
import plistlib
import subprocess
from xml.etree import ElementTree as XML

import updates

NAMESPACE = "http://www.andymatuschak.org/xml-namespaces/sparkle"
XML.register_namespace("sparkle", NAMESPACE)


def render(info, url, size, signature):
    name = info["CFBundleName"]
    version = info["CFBundleShortVersionString"]
    sparkle = "{" + NAMESPACE + "}"
    rss = XML.Element("rss", version="2.0")
    channel = XML.SubElement(rss, "channel")
    XML.SubElement(channel, "title").text = name
    XML.SubElement(channel, sparkle + "bundleIdentifier").text = info["CFBundleIdentifier"]
    item = XML.SubElement(channel, "item")
    XML.SubElement(item, "title").text = f"{name} {version}"
    XML.SubElement(item, sparkle + "version").text = info["CFBundleVersion"]
    XML.SubElement(item, sparkle + "shortVersionString").text = version
    XML.SubElement(item, sparkle + "minimumSystemVersion").text = info["LSMinimumSystemVersion"]
    file = XML.SubElement(item, "enclosure", url=url, length=str(size), type="application/octet-stream")
    file.set(sparkle + "edSignature", signature)
    XML.indent(rss, space="  ")
    return XML.tostring(rss, encoding="utf-8", xml_declaration=True) + b"\n"


def require_key(tools):
    key = subprocess.check_output(
        [tools / "generate_keys", "--account", updates.ACCOUNT, "-p"], text=True).strip()
    if key != updates.PUBLIC_KEY:
        raise SystemExit("Keychain account does not match the Sparkle public key.")


def create(tools, apps, image, version):
    """Sign the final bytes after stapling, then authenticate every output before publishing."""
    signer = [tools / "sign_update", "--account", updates.ACCOUNT]
    signature = subprocess.check_output([*signer, "-p", image], text=True).strip()
    subprocess.run([*signer, "--verify", image, signature], check=True)
    url = f"{updates.RELEASES}/download/v{version}/{image.name}"
    feeds = []
    for app in apps:
        info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
        path = image.with_name(app.stem + ".xml")
        path.write_bytes(render(info, url, image.stat().st_size, signature))
        subprocess.run([*signer, path], check=True)
        subprocess.run([*signer, "--verify", path], check=True)
        feeds.append(path)
    return feeds
