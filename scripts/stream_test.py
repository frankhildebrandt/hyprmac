"""Screen capture checks for the isolated HyprMac app fixture."""


def check_selection(command, mcp):
    def selected():
        return command("desktop", "status")["stream"]["apps"]

    bundle = "de.frankhildebrandt.HyprMac"
    assert selected() == []
    assert mcp("animation_stream", bundle=bundle, enabled=True)["accepted"]
    assert selected() == [bundle]
    command("animation", "live_resize", bundle, "true")
    assert command("desktop", "status")["liveResizeApps"] == [bundle]
    assert selected() == []
    assert mcp("animation_live_resize", bundle=bundle, enabled=False)["accepted"]
    assert selected() == [bundle]
    print("Direct resize excluded the exact bundle from capture over CLI and MCP")
    command("animation", "stream", bundle, "false")
    assert selected() == []
    print("MCP enabled capture for the fixture and CLI disabled it while paused")


def check_other_app(command, status, wait_for, app):
    command("animation", "stream", app + ".beta", "true")
    before = status()["windows"]
    command("layout", "ratio", "0.55")
    wait_for(lambda: all(w["atTarget"] for w in status()["windows"]))
    after = status()
    assert [w["frame"] for w in before] != [w["frame"] for w in after["windows"]]
    stream = after["stream"]
    assert stream["permission"] == "idle"
    assert stream["active"] == stream["panels"] == stream["revealed"] == 0
    print("A different bundle ID kept both windows on the direct AX path")


def check_capture(command, status, wait_for, config, toggle_visibility):
    def streams():
        return status()["stream"]

    windows = status()["windows"]
    app = windows[0]["app"]
    assert app and all(w["app"] == app for w in windows)
    assert streams()["active"] == 0
    check_other_app(command, status, wait_for, app)
    windows = status()["windows"]
    config.write_text(f'stream("{app}")')
    command("config", "reload")
    assert streams()["apps"] == [app]
    if streams()["permission"] == "denied":
        command("layout", "ratio", "0.60")
        wait_for(lambda: all(w["atTarget"] for w in status()["windows"]))
        assert [w["frame"] for w in windows] != [w["frame"] for w in status()["windows"]]
        assert streams()["active"] == streams()["panels"] == streams()["revealed"] == 0
        print("Screen recording unavailable, both AX windows reached the new layout")
    else:
        wait_for(lambda: streams()["ready"] == 2)
        assert streams()["active"] == 2
        print("Two isolated SCStreams delivered window images")
        config.write_text('stream("*")')
        wait_for(lambda: status()["configError"] != "")
        assert streams()["apps"] == [app] and streams()["ready"] == 2
        config.write_text(f'stream("{app}")')
        wait_for(lambda: status()["configError"] == "")
        print("An invalid Lua reload kept the previous selection and streams")
        command("layout", "ratio", "0.60")
        wait_for(lambda: streams()["presenting"] == 2)
        wait_for(lambda: streams()["revealed"] == 2)
        assert streams()["presenting"] == 0 and streams()["timeouts"] == 0
        assert all(w["atTarget"] for w in status()["windows"])
        print("Both previews handed off to the real windows")
        check_reversal(command, status, wait_for, config, app)
        check_cancellation(command, status, wait_for, app)
        toggle_visibility()
        wait_for(lambda: streams()["active"] == 0)
        assert streams()["ready"] == streams()["panels"] == 0
        toggle_visibility()
        wait_for(lambda: streams()["ready"] == 2)
        print("Hiding and showing the application released and rebuilt both streams")
    command("animation", "stream", app, "false")
    assert streams()["active"] == 0


def check_reversal(command, status, wait_for, config, app):
    config.write_text(f'stream("{app}") option("layout_ms", 1200) '
                      'option("resize_ms", 1200) bezier(0, 0, 1, 1)')
    command("config", "reload")

    def left():
        return min(status()["windows"], key=lambda window: window["frame"][0])

    initial = left()["frame"][2]
    command("layout", "ratio", "0.40")
    wait_for(lambda: left()["frame"][2] < initial * 0.8 and left()["atTarget"])
    wait_for(lambda: "previewFrame" in left())
    wait_for(lambda: left()["previewFrame"][2] < initial * 0.89)
    before = left()["previewFrame"][2]
    command("layout", "ratio", "0.60")
    wait_for(lambda: left()["frame"][2] == initial and left()["atTarget"])
    after = left()["previewFrame"][2]
    assert abs(before - after) < initial * 0.08, (initial, before, after)
    wait_for(lambda: status()["stream"]["presenting"] == 0)
    assert status()["stream"]["revealed"] == 4
    print("Reversal continued from the presentation layer")


def check_cancellation(command, status, wait_for, app):
    def ready():
        return status()["stream"]["ready"] == 2

    def stopped():
        state = status()
        assert state["stream"]["presenting"] == state["stream"]["active"] == 0
        assert state["stream"]["panels"] == state["stream"]["ready"] == 0
        assert all("previewFrame" not in window for window in state["windows"])

    command("layout", "ratio", "0.5")
    wait_for(lambda: status()["stream"]["presenting"] == 2)
    command("animation", "stream", app, "false")
    stopped()
    wait_for(lambda: all(w["atTarget"] for w in status()["windows"]))
    command("animation", "stream", app, "true")
    wait_for(ready)
    workspace = status()["active"]
    command("workspace", "focus", "empty")
    stopped()
    wait_for(lambda: all(w["minimized"] for w in status()["windows"]))
    command("workspace", "focus", workspace)
    wait_for(ready)
    command("desktop", "enable", "false")
    stopped()
    command("desktop", "enable", "true")
    wait_for(ready)
    print("Disable, hide and pause removed previews and released both streams")


def check_displays(command, status, wait_for, config):
    wait_for(lambda: len(status()["displays"]) > 0)
    count = 2 * len(status()["displays"])

    def tiled():
        windows = status()["windows"]
        return len(windows) == count and all(w["atTarget"] for w in windows)

    wait_for(tiled)
    windows = status()["windows"]
    app = windows[0]["app"]
    assert app and all(w["app"] == app for w in windows)
    assert len({w["workspace"] for w in windows}) == count // 2, windows
    command("animation", "stream", app, "true")
    assert status()["stream"]["permission"] == "granted", "Screen recording permission required"
    wait_for(lambda: status()["stream"]["ready"] == count)
    assert status()["stream"]["panels"] == count // 2, "Prepare one panel per display"
    for gap in (77, 8):
        before = status()["stream"]["revealed"]
        config.write_text(f'stream("{app}") option("gap", {gap})')
        command("config", "reload")
        wait_for(lambda: status()["stream"]["revealed"] == before + count)
        assert tiled() and not status()["error"]
        assert not status()["stream"]["presenting"] and not status()["stream"]["timeouts"]
        assert status()["stream"]["panels"] == count // 2
        print(f"Gap {gap}: {count} handoffs across {count // 2} displays")
    command("animation", "stream", app, "false")
    assert status()["stream"]["panels"] == 0
