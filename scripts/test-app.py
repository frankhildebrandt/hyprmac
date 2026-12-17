"""Run only against a private instance and the windows of its own helper."""
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import time
import uuid

root = Path(__file__).resolve().parents[1]
app = root / ".build/xcode/Build/Products/Release/HyprMac.app/Contents/MacOS/HyprMac"
cli = root / ".build/release/hyprmacctl"
token = str(uuid.uuid4()).upper()
env = dict(os.environ, HYPRMAC_TEST_SESSION=token)
crossing = sys.argv[1:] == ["--gesture-displays"]
if crossing or sys.argv[1:] == ["--gestures"]:
    env["HYPRMAC_TEST_GESTURES"] = "1"
directory = Path("/private/tmp") / ("hyprmac-" + token)
directory.mkdir(mode=0o700)


def command(*args):
    return json.loads(subprocess.check_output([cli, *args], env=env, text=True))


def mcp(tool, **arguments):
    request = {"jsonrpc": "2.0", "id": 11, "method": "tools/call",
               "params": {"name": tool, "arguments": arguments}}
    reply = subprocess.check_output([cli, "mcp"], input=json.dumps(request) + "\n",
                                    env=env, text=True)
    content = json.loads(reply)["result"]["content"][0]
    assert content["type"] == "text"
    return json.loads(content["text"])


def wait_for(predicate, attempts=60):
    for _ in range(attempts):
        if server.poll() is not None:
            raise RuntimeError("HyprMac exited before the test completed")
        if predicate():
            return
        time.sleep(0.1)
    raise AssertionError("Timed out with " + str(command("desktop", "status")))


drops = sys.argv[1:] == ["--drops"]
keyboard = sys.argv[1:] == ["--keyboard"]
workspace_rules = sys.argv[1:] == ["--workspace-rules"]
all_displays = drops or crossing or keyboard or workspace_rules or sys.argv[1:] == ["--stream-displays"]
fixture = subprocess.Popen([app, "--fixture-displays" if all_displays else "--fixture"], env=env)
server = subprocess.Popen([app, "--test", str(fixture.pid)], env=env)
try:
    # A cold launch of the signed bundle can outlast the normal window transition budget.
    wait_for(lambda: (directory / "control.sock").is_socket(), attempts=200)
    status = command("desktop", "status")
    assert status["enabled"] is False
    assert status["trusted"], "Accessibility permission required"
    if sys.argv[1:] == ["--stream"]:
        from stream_test import check_selection
        check_selection(command, mcp)
    print("Private app session ready")
    command("desktop", "enable", "true")

    def status():
        return command("desktop", "status")

    if sys.argv[1:] == ["--workspaces"]:
        from workspace_test import check_workspaces
        check_workspaces(command, mcp, status, wait_for)
        command("app", "quit")
        assert server.wait(timeout=5) == 0
        sys.exit(0)

    if sys.argv[1:] == ["--gestures"]:
        from gesture_test import check_drop, check_outline_resize, check_resize
        assert "drag" in status()
        check_resize(server, fixture, command, status, wait_for)
        check_drop(server, fixture, command, status, wait_for, mcp)
        check_outline_resize(server, fixture, status, wait_for)
        command("app", "quit")
        assert server.wait(timeout=5) == 0
        sys.exit(0)

    if sys.argv[1:] == ["--recovery"]:
        from recovery_test import check_recovery
        try:
            check_recovery(command, directory, fixture, server, status, wait_for)
        finally:
            if (directory / "control.sock").is_socket():
                subprocess.run([cli, "app", "quit"], env=env, capture_output=True)
        sys.exit(0)

    if all_displays:
        if workspace_rules:
            from workspace_rules_test import check_workspace_rules
            check_workspace_rules(command, mcp, status, wait_for, directory / "config.lua")
        elif keyboard:
            from keyboard_test import check_keyboard
            check_keyboard(command, mcp, status, wait_for)
        elif crossing:
            from gesture_test import check_crossing
            check_crossing(server, fixture, status, wait_for)
        elif drops:
            from drop_test import check_drops
            check_drops(fixture, command, mcp, status, wait_for)
        else:
            from stream_test import check_displays
            check_displays(command, status, wait_for, directory / "config.lua")
        command("app", "quit")
        assert server.wait(timeout=5) == 0
        sys.exit(0)

    def minimized():
        windows = status()["windows"]
        return len(windows) == 2 and all(w["minimized"] for w in windows)

    def tiled():
        windows = status()["windows"]
        return len(windows) == 2 and all(w["atTarget"] and not w["minimized"] for w in windows)

    wait_for(tiled)
    windows = status()["windows"]
    assert windows[0]["frame"] != windows[1]["frame"]
    print("Both AX windows reached separate tiles")
    if len(sys.argv) == 1:
        command("window", "focus", windows[0]["id"])
        fixture.send_signal(signal.SIGURG)
        wait_for(lambda: len(status()["windows"]) == 2 and
                 all(w["hidden"] and not w["atTarget"] for w in status()["windows"]))
        command("workspace", "focus", "empty")
        assert not any(w["minimized"] for w in status()["windows"])
        command("workspace", "focus", windows[0]["workspace"])
        fixture.send_signal(signal.SIGURG)
        wait_for(tiled)
        assert [w["frame"] for w in status()["windows"]] == [w["frame"] for w in windows]
        print("Hiding the app suspended both tiles without minimizing its windows")
    command("window", "focus", windows[0]["id"])
    if sys.argv[1:] == ["--stream"]:
        from stream_test import check_capture
        check_capture(command, status, wait_for, directory / "config.lua",
                      lambda: fixture.send_signal(signal.SIGURG))
    initial = status()["active"]
    command("workspace", "focus", "empty")
    wait_for(minimized)
    command("workspace", "focus", initial)
    wait_for(tiled)
    print("Both windows returned from an inactive workspace")
    config = directory / "config.lua"
    config.write_text("option('gap', 25) option('layout_ms', 0)")
    wait_for(lambda: status()["gap"] == 25 and tiled())
    config.write_text("option('gap', -1)")
    wait_for(lambda: status()["configError"] != "")
    assert status()["gap"] == 25
    print("Live reload applied and rejected invalid changes atomically")
    config.write_text("option('gap', 10)")
    command("config", "reload")
    command("layout", "set", "master")
    command("window", "set_floating", windows[0]["id"], "true")
    command("workspace", "focus", "empty")
    wait_for(minimized)
    command("app", "quit")
    assert server.wait(timeout=5) == 0
    (directory / "control.sock").unlink(missing_ok=True)
    assert fixture.poll() is None
    server = subprocess.Popen([app, "--test", str(fixture.pid)], env=env)
    wait_for(lambda: (directory / "control.sock").is_socket() and server.poll() is None)
    assert status()["enabled"], "The last enabled state should survive an ordinary quit"
    assert status()["login"] == "isolated"
    wait_for(minimized)
    assert status()["active"] == "empty"
    command("workspace", "focus", initial)
    wait_for(tiled)
    assert status()["layout"] == "master"
    assert status()["windows"][0]["floating"]
    print("Session restored the layout, floating window and active workspace")

    def arranged(side_by_side):
        state = status()
        tiles = [w for w in state["windows"] if not w["floating"]]
        if len(tiles) != 2 or not all(w["atTarget"] and not w["minimized"] for w in tiles):
            return False
        axis = 0 if side_by_side else 1
        a, b = sorted((w["frame"] for w in tiles), key=lambda frame: frame[axis])
        gap = b[axis] - a[axis] - a[axis + 2]
        return (abs(gap - state["gap"]) <= 1 and a[1 - axis] == b[1 - axis]
                and a[3 - axis] == b[3 - axis] and not state["error"])

    fixture.send_signal(signal.SIGUSR1)
    wait_for(lambda: arranged(side_by_side=False))
    fixture.send_signal(signal.SIGUSR1)
    wait_for(tiled)
    command("window", "set_floating", windows[0]["id"], "false")
    wait_for(lambda: arranged(side_by_side=True))
    print("Master stacked wide windows and returned to columns when they fit")
    assert mcp("layout_set", layout="dwindle")["accepted"]
    assert status()["layout"] == "dwindle"
    print("MCP changed the running app and CLI read the result")
    history = command("events", "since", "0")
    assert any(event["name"] == "layout.set" for event in history["events"])
    assert any(event["name"] == "window.removed" for event in history["events"])
    assert command("events", "since", str(history["cursor"]))["events"] == []
    fixture.send_signal(signal.SIGUSR2)
    wait_for(lambda: sum(w["minimized"] for w in status()["windows"]) == 1)
    manual = next(w["id"] for w in status()["windows"] if w["minimized"])
    command("workspace", "focus", "empty")
    wait_for(minimized)
    command("workspace", "focus", initial)
    wait_for(lambda: [w["id"] for w in status()["windows"] if w["minimized"]] == [manual])
    command("desktop", "enable", "false")
    assert [w["id"] for w in status()["windows"] if w["minimized"]] == [manual]
    print("A window minimized outside HyprMac stayed minimized")
    shutil.copyfile(root / "Examples/config.lua", config)
    command("config", "reload")
    assert status()["configError"] == "" and status()["gap"] == 8
    print("Bundled Lua configuration loaded")
    command("app", "quit")
    assert server.wait(timeout=5) == 0
    (directory / "control.sock").unlink(missing_ok=True)
    server = subprocess.Popen([app, "--test", str(fixture.pid)], env=env)
    wait_for(lambda: (directory / "control.sock").is_socket())
    assert not status()["enabled"]
    assert status()["recovery"] == "off"
    print("Startup recovered both the enabled state and an explicit pause")
    command("app", "quit")
    assert server.wait(timeout=5) == 0
finally:
    for child in (server, fixture):
        if child.poll() is None:
            child.terminate()
            child.wait(timeout=5)
    shutil.rmtree(directory)
