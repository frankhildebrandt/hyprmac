"""Exercise process recovery exclusively inside a private two-window session."""
import signal
import subprocess
import time


def check_recovery(command, directory, fixture, server, status, wait_for):
    def ready():
        state = status()
        return len(state["windows"]) == 2 and all(w["atTarget"] for w in state["windows"])

    wait_for(ready)
    command("window", "focus", status()["windows"][0]["id"])
    command("layout", "set", "master")
    wait_for(ready)
    wait_for(lambda: (directory / "state.json").exists() and
             '"master"' in (directory / "state.json").read_text())
    assert status()["recovery"] == "armed"
    original = status()["windows"]
    server.send_signal(signal.SIGTRAP)
    assert server.wait(timeout=6) == -signal.SIGTRAP

    for _ in range(80):
        try:
            if ready():
                break
        except subprocess.CalledProcessError:
            pass
        time.sleep(0.1)
    else:
        raise AssertionError("The private process did not return")

    state = status()
    assert state["recovery"] == "cooldown" and state["enabled"]
    assert state["layout"] == "master" and state["windows"] == original
    assert all(w["id"].startswith(f"{fixture.pid}-") for w in state["windows"])
    print("A private crash restored the selected layout and re-enabled tiling once")
    fixture.send_signal(signal.SIGURG)
    until = time.monotonic() + 65
    while status()["recovery"] == "cooldown" and time.monotonic() < until:
        time.sleep(0.5)
    assert status()["recovery"] == "armed"
    command("desktop", "enable", "false")
    assert status()["recovery"] == "off"
    print("The watcher rearmed after one minute and stopped on pause")
    command("app", "quit")
    for _ in range(50):
        if not (directory / "control.sock").exists():
            break
        time.sleep(0.1)
    else:
        raise AssertionError("The recovered process did not exit")
    time.sleep(0.4)
    assert not (directory / "control.sock").exists()
    print("Explicit quit left the private session stopped")
