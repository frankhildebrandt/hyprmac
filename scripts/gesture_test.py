"""Drive a held gesture inside a test session, without posting global input events."""
import signal


def check_resize(server, fixture, command, status, wait_for):
    def tiles():
        return {w["id"]: w["frame"] for w in status()["windows"] if w["atTarget"]}

    wait_for(lambda: len(tiles()) == 2)
    original = tiles()
    app = status()["windows"][0]["app"]
    command("animation", "live_resize", app, "true")
    server.send_signal(signal.SIGUSR1)
    wait_for(lambda: status()["drag"]["id"] in original)
    grabbed = status()["drag"]["id"]
    peer, = [key for key in original if key != grabbed]
    fixture.send_signal(signal.SIGWINCH)

    def resized():
        drag = status()["drag"]
        return (drag["kind"] == "resize" and list(drag["live"]) == [peer]
                and drag["live"][peer][2] == original[peer][2] - 80)

    wait_for(resized)
    assert status()["stream"]["permission"] == "idle"
    preview = status()["drag"]["frames"]
    server.send_signal(signal.SIGUSR2)
    wait_for(lambda: tiles() == preview)
    assert status()["drag"]["id"] == ""
    print("A held gesture resized only the allowed neighbor and committed matching frames")
