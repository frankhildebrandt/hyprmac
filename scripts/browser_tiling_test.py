"""Verify native browser chrome using only the two windows of the isolated browser."""

import json
from pathlib import Path
import shutil
import subprocess


def check_tiling(session, browser, cli):
    app = browser.parents[3] / "HyprMac.app/Contents/MacOS/HyprMac"
    directory = Path("/private/tmp") / ("hyprmac-" + session.env["HYPRMAC_TEST_SESSION"])

    def desktop(*args):
        return json.loads(subprocess.check_output([cli, *args], env=session.env, timeout=8))

    def tiled():
        return len(session.command("status")["tiled"])

    assert tiled() == 0
    directory.mkdir(mode=0o700)
    manager = subprocess.Popen([app, "--test", str(session.app.pid)], env=session.env)
    try:
        session.wait((directory / "control.sock").is_socket, True, timeout=20)
        assert desktop("desktop", "status")["trusted"], "Accessibility permission required"
        desktop("desktop", "enable", "true")
        session.wait(tiled, 2)
        windows = desktop("desktop", "status")["windows"]
        assert len(windows) == 2 and all(w["pid"] == session.app.pid for w in windows)
        target = windows[0]["id"]
        desktop("window", "set_floating", target, "true")
        session.wait(tiled, 1)
        desktop("window", "set_floating", target, "false")
        session.wait(tiled, 2)
        desktop("desktop", "enable", "false")
        session.wait(tiled, 0)
        desktop("desktop", "enable", "true")
        session.wait(tiled, 2)
        desktop("app", "quit")
        assert manager.wait(timeout=8) == 0
        session.wait(tiled, 0)
        print("Native chrome followed tiling, floating, pause, resume and HyprMac exit.")
    finally:
        if manager.poll() is None:
            manager.terminate()
            manager.wait(timeout=5)
        shutil.rmtree(directory)
