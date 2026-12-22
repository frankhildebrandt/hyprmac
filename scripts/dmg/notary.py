"""Only an accepted Apple submission may be stapled for distribution."""
import json
import subprocess
from uuid import UUID


def notarize(image, profile):
    def request(*args):
        options = ["--keychain-profile", profile, "--output-format", "json"]
        return json.loads(subprocess.check_output(["xcrun", "notarytool", *args, *options]))

    submission = str(UUID(request("submit", image)["id"]))
    print(f"Apple submission {submission}", flush=True)
    result = request("wait", submission, "--timeout", "1h")
    if result.get("id") != submission or result.get("status") != "Accepted":
        raise SystemExit(f"Notarization {submission} not accepted: {result.get('status')}")
    subprocess.run(["xcrun", "stapler", "staple", image], check=True)
