"""Screen capture checks for the isolated HyprMac app fixture."""


def check_selection(command):
    def selected():
        return command("desktop", "status")["stream"]["apps"]

    bundle = "de.frankhildebrandt.HyprMac"
    assert selected() == []
    command("animation", "stream", bundle, "true")
    assert selected() == [bundle]
    command("animation", "stream", bundle, "false")
    assert selected() == []
    print("Capture selection works while paused")


def check_capture(command, status, wait_for, config):
    def streams():
        return status()["stream"]

    windows = status()["windows"]
    app = windows[0]["app"]
    assert app and all(w["app"] == app for w in windows)
    assert streams()["active"] == 0
    config.write_text(f'stream("{app}")')
    command("config", "reload")
    assert streams()["apps"] == [app]
    if streams()["permission"] == "denied":
        assert streams()["active"] == 0
        print("Screen recording unavailable, no stream started")
    else:
        wait_for(lambda: streams()["ready"] == 2)
        assert streams()["active"] == 2
        print("Two isolated SCStreams delivered window images")
        command("layout", "ratio", "0.60")
        wait_for(lambda: streams()["presenting"] == 2)
        wait_for(lambda: streams()["revealed"] == 2)
        assert streams()["presenting"] == 0 and streams()["timeouts"] == 0
        assert all(w["atTarget"] for w in status()["windows"])
        print("Both previews handed off to the real windows")
    command("animation", "stream", app, "false")
    assert streams()["active"] == 0
