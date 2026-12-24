"""Run one nonactivating WebKit panel. It opens a window, so ask the user of this Mac before each run."""

from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import signal
import subprocess
from tempfile import TemporaryDirectory
from threading import Thread

ROOT = Path(__file__).resolve().parents[1]
PAGE = Path(__file__).with_name("browser-pin-page.html").read_text()
LINKS = {"/link", "/blank", "/enter", "/enter-blank", "/middle", "/query"}
FRAGMENTS = {"/fragment", "/empty-fragment"}
REDIRECTS = {"/redirect", "/post"}
BLOCKED = {"/automatic", "/popup", "/replay", "/rewrite"}
SCENARIOS = LINKS | REDIRECTS | BLOCKED | FRAGMENTS


class Page(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.server.target is None:
            self.respond("<title>destination</title>")
            return
        if self.path == "/go":
            self.redirect("/redirect")
        elif self.path in SCENARIOS:
            self.respond(PAGE.replace("TARGET_ORIGIN", self.server.target))
        else:
            self.send_error(404)

    def do_POST(self):
        if (self.server.target and self.path == "/submit"
                and self.headers.get("Content-Length") == "6" and self.rfile.read(6) == b"test=1"):
            self.redirect("/post")
        else:
            self.send_error(400)

    def redirect(self, path):
        self.send_response(302)
        self.send_header("Location", self.server.target + path)
        self.send_header("Content-Length", "0")
        self.end_headers()

    def respond(self, html):
        body = html.encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_request(self, code, size=None):
        self.server.requests.append((self.command, self.path, code))


@contextmanager
def pages(target=None):
    with ThreadingHTTPServer(("127.0.0.1", 0), Page) as server:
        server.target = target
        server.requests = []
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            yield server
        finally:
            server.shutdown()
            thread.join()


def check_requests(origin, target):
    for path in SCENARIOS:
        if ("GET", path, 200) not in origin:
            raise SystemExit(f"Missing test page: {path}")
    for request in [("GET", "/go", 302), ("POST", "/submit", 302)]:
        if origin.count(request) != 1:
            raise SystemExit(f"Expected exactly one {request}")

    # WebKit may follow a 302 before the app can cancel the response.
    direct = [r for r in target if r[1] not in REDIRECTS]
    expected = (LINKS - {"/query"}) | {"/query?filter%5Bstate%5D=A%7CB"}
    if sorted(direct) != sorted(("GET", path, 200) for path in expected):
        raise SystemExit(f"Expected only the deliberate links, once each: {direct}")
    for path in FRAGMENTS:
        if origin.count(("GET", path, 200)) != 1:
            raise SystemExit(f"Unexpected document reload for {path}")
    if any(method == "POST" for method, _, _ in target):
        raise SystemExit("Unexpected POST on the target port")


def run():
    subprocess.run(["swift", "build", "--build-tests"], cwd=ROOT, check=True)
    with TemporaryDirectory() as root, pages() as target, pages(
        f"http://127.0.0.1:{target.server_port}"
    ) as origin:
        env = dict(os.environ, HYPRBROWSER_PIN_TEST=root, PIN_ORIGIN=str(origin.server_port),
                   PIN_TARGET=str(target.server_port))
        command = ["swift", "test", "--skip-build", "--disable-xctest", "--filter", "webKitPinNavigation"]
        with subprocess.Popen(command, cwd=ROOT, env=env, start_new_session=True) as test:
            try:
                status = test.wait(timeout=120)
            finally:
                if test.poll() is None:
                    os.killpg(test.pid, signal.SIGKILL)
                print("Pin origin:", origin.requests)
                print("Direct target requests:", [r for r in target.requests if r[1] not in REDIRECTS])
                print("Redirect target requests:", [r for r in target.requests if r[1] in REDIRECTS])
        report = Path(root) / "finished"
        completed = {"/" + name for name in report.read_text().splitlines()} if report.is_file() else set()
        if completed != SCENARIOS:
            print("Unconfirmed cases:", sorted(SCENARIOS - completed))
        check_requests(origin.requests, target.requests)
        if status or completed != SCENARIOS:
            raise SystemExit("WebKit pin test failed or did not finish")


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, signal.default_int_handler)
    run()
