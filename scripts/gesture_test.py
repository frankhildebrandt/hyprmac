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
    assert status()["drag"]["panels"] == 1
    preview = status()["drag"]["frames"]
    server.send_signal(signal.SIGUSR2)
    wait_for(lambda: tiles() == preview)
    assert status()["drag"]["id"] == ""
    print("A held gesture resized only the allowed neighbor and committed matching frames")


def check_drop(server, fixture, command, status, wait_for, mcp):
    def tiles():
        return {w["id"]: w["frame"] for w in status()["windows"] if w["atTarget"]}

    original = tiles()
    app = status()["windows"][0]["app"]
    command("animation", "live_resize", app, "false")
    server.send_signal(signal.SIGUSR1)
    wait_for(lambda: status()["drag"]["id"] in original)
    assert status()["drag"]["panels"] == 0
    fixture.send_signal(signal.SIGALRM)
    wait_for(lambda: status()["drag"]["kind"] == "drop" and status()["drag"]["panels"] == 1)
    drag = status()["drag"]
    assert not drag["live"] and status()["stream"]["permission"] == "idle"
    assert len(drag["frames"]) == 2 and drag["frames"] != original
    command("desktop", "preview", "false")
    wait_for(lambda: not status()["drag"]["panels"])
    assert mcp("desktop_preview", enabled=True)["accepted"]
    wait_for(lambda: status()["drag"]["panels"] == 1)
    server.send_signal(signal.SIGUSR2)
    wait_for(lambda: status()["drag"]["panels"] == 0 and tiles() == drag["frames"])
    print("The nonactivating drop preview matched the final swap and closed on release")


def check_outline_resize(server, fixture, status, wait_for):
    assert not status()["liveResizeApps"]
    server.send_signal(signal.SIGUSR1)
    wait_for(lambda: status()["drag"]["id"] != "")
    fixture.send_signal(signal.SIGWINCH)
    wait_for(lambda: status()["drag"]["panels"] == 1)
    drag = status()["drag"]
    assert drag["kind"] == "resize" and not drag["live"] and len(drag["frames"]) == 2
    server.send_signal(signal.SIGUSR2)
    wait_for(lambda: {w["id"]: w["frame"] for w in status()["windows"] if w["atTarget"]}
             == drag["frames"])
    assert status()["drag"]["panels"] == 0
    print("An empty allowlist retained the outlines without making any live AX writes")


def check_crossing(server, fixture, status, wait_for):
    count = len(status()["displays"])
    if count < 2:
        print("Skipping cross-display preview on a single display")
        return

    def tiles():
        return {w["id"]: w["frame"] for w in status()["windows"] if w["atTarget"]}

    wait_for(lambda: len(tiles()) == 2 * count)
    original = tiles()
    server.send_signal(signal.SIGUSR1)
    wait_for(lambda: status()["drag"]["id"] in original)
    fixture.send_signal(signal.SIGUSR1)
    wait_for(lambda: status()["drag"]["kind"] == "drop" and status()["drag"]["panels"] == 2)
    prediction = dict(original)
    prediction.update(status()["drag"]["frames"])
    assert prediction != original
    server.send_signal(signal.SIGUSR2)
    wait_for(lambda: status()["drag"]["panels"] == 0 and tiles() == prediction)
    assert not status()["error"]
    print(f"Preview on exactly two of {count} displays matched every committed tile")
