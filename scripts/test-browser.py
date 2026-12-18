"""Run one visible HyprBrowser session, using only two test windows and local pages."""

from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
from threading import Thread
import time
import uuid

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / ".build/xcode/Build/Products/Release/HyprBrowser.app/Contents/MacOS/HyprBrowser"
CLI = ROOT / ".build/release/hyprmacctl"
CONFIG = """
workspace("work")
workspace("personal")
window("Development", {workspace="work", autostart=true})
window("Docs", {workspace="work"})
"""


class TestPage(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path not in ("/write", "/read", "/history"):
            self.send_error(404)
            return
        body = b"""<!doctype html><meta charset="utf-8">
        <style>body{font:24px system-ui;padding:8vw;color:#146f77}</style>
        <main>HyprBrowser - Locally isolated profile check</main>
        <script>
        if (location.pathname == "/write") {
          document.cookie = "profile=work; path=/; SameSite=Lax";
          localStorage.setItem("workspace","work");
        }
        let cookie = document.cookie.includes("profile=work");
        let store = localStorage.getItem("workspace") === "work";
        document.title = cookie && store ? "shared" : !cookie && !store ? "separate" : "mixed";
        if (location.pathname == "/history") document.title = "history";
        </script>"""
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Security-Policy",
                         "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'")
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *_):
        pass


@contextmanager
def local_pages():
    with ThreadingHTTPServer(("127.0.0.1", 0), TestPage) as http:
        thread = Thread(target=http.serve_forever, daemon=True)
        thread.start()
        try:
            yield f"http://127.0.0.1:{http.server_port}"
        finally:
            http.shutdown()
            thread.join(timeout=3)


class Session:
    def __init__(self):
        token = str(uuid.uuid4()).upper()
        self.env = dict(os.environ, HYPRMAC_TEST_SESSION=token)
        self.root = Path("/private/tmp") / ("hyprbrowser-" + token)
        self.app = None

    def command(self, *args):
        return json.loads(subprocess.check_output(
            [CLI, "browser", *args], env=self.env, text=True, timeout=8))

    def mcp(self, tool, **arguments):
        request = {"jsonrpc": "2.0", "id": 1, "method": "tools/call",
                   "params": {"name": "browser_" + tool, "arguments": arguments}}
        reply = subprocess.check_output([CLI, "mcp"], env=self.env, text=True,
                                        input=json.dumps(request) + "\n", timeout=8)
        return json.loads(json.loads(reply)["result"]["content"][0]["text"])

    def wait(self, read, expected, timeout=12):
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            if self.app.poll() is not None:
                raise RuntimeError("The isolated browser quit unexpectedly")
            actual = read()
            if actual == expected:
                return
            time.sleep(0.1)
        raise AssertionError(f"Expected {expected}, received {actual}")

    def title(self, window):
        return self.command("tab", "list", window, "0")["tabs"][0]["title"]

    def check_navigation(self, origin):
        self.command("navigate", "Docs", origin + "/read")
        self.wait(lambda: self.title("Docs"), "shared")
        self.command("navigate", "Docs", origin + "/history")
        self.wait(lambda: self.title("Docs"), "history")
        self.mcp("back", window="Docs")
        self.wait(lambda: self.title("Docs"), "shared")
        self.command("forward", "Docs")
        self.wait(lambda: self.title("Docs"), "history")
        self.command("back", "Docs")
        self.wait(lambda: self.title("Docs"), "shared")
        assert self.command("tab", "search", "Docs", "shared", "0")["total"] == 1

    def check(self, origin, tiling):
        self.wait((self.root / "control.sock").is_socket, True, timeout=20)
        initial = self.command("status")
        assert "configError" not in initial and initial["loadedPages"] == 0, initial
        assert [w["name"] for w in initial["windows"]] == ["Development"]
        self.command("tab", "open", "Development", origin + "/write")
        self.wait(lambda: self.title("Development"), "shared")
        docs = self.mcp("window_activate", window="Docs")["window"]
        if tiling:
            from browser_tiling_test import check_tiling
            check_tiling(self, APP, CLI)
        self.mcp("tab_open", window=docs, address=origin + "/read")
        self.wait(lambda: self.title("Docs"), "shared")
        self.check_navigation(origin)
        self.command("workspace", "switch", docs, "personal")
        self.command("tab", "open", docs, origin + "/read")
        self.wait(lambda: self.title("Docs"), "separate")
        self.command("workspace", "switch", "Docs", "work")
        assert self.title("Docs") == "shared"
        assert self.command("status")["loadedPages"] == 3
        self.command("window", "toggle", "Docs")
        self.wait(lambda: docs in self.command("status")["visible"], False)
        assert self.mcp("window_activate", window="Docs")["window"] == docs
        self.wait(lambda: docs in self.command("status")["visible"], True)
        for view in ("horizontal", "minimal", "content", "configured"):
            self.command("window", "mode", docs, view)
        replacement = self.root / "replacement.lua"
        replacement.write_text(CONFIG + '\noption("mode", "horizontal")\n')
        replacement.replace(self.root / "config.lua")
        self.wait(lambda: [w["view"] for w in self.command("status")["windows"]],
                  ["horizontal", "horizontal"])
        self.command("window", "close", docs)
        self.wait(lambda: self.command("status")["loadedPages"], 1)
        self.command("quit")
        result = self.app.wait(timeout=8)
        assert result == 0, result
        print("Window, profile, WebKit storage, navigation, search, CLI, MCP and reload checks passed.")

    def run(self, tiling=False):
        self.root.mkdir(mode=0o700)
        try:
            (self.root / "config.lua").write_text(CONFIG)
            with local_pages() as origin:
                self.app = subprocess.Popen([APP], env=self.env)
                self.check(origin, tiling)
        finally:
            if self.app and self.app.poll() is None:
                self.app.terminate()
                self.app.wait(timeout=5)
            shutil.rmtree(self.root)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tiling", action="store_true", help="Tile only this session's two windows")
    Session().run(parser.parse_args().tiling)
