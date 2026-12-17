"""Exercise manual placement with a separate accessory app."""
from collections import Counter
import signal
import time


def check_drops(fixture, command, mcp, status, wait_for):
    def tiles():
        return {w["id"]: w["frame"] for w in status()["windows"] if w["atTarget"]}

    def center(frame):
        x, y, width, height = frame
        return x + width / 2, y + height / 2

    def matches(frame, other):
        return all(abs(a - b) <= 1 for a, b in zip(frame, other))

    def arranged(as_expected):
        current = tiles()
        return (set(current) == set(as_expected)
                and all(matches(current[k], f) for k, f in as_expected.items()))

    count = len(status()["displays"])
    assert count > 0
    wait_for(lambda: len(tiles()) == count * 2)
    original = tiles()
    command("desktop", "reveal", "toggle")
    wait_for(lambda: len(tiles()) == len(original) and tiles() != original)
    after_edge = tiles()
    changed = {key for key, frame in after_edge.items() if not matches(frame, original[key])}
    assert len(changed) == 2 and all(original[key][0] >= 0 for key in changed)
    assert status()["desktopEdge"] == 144
    assert (max(original[key][0] + original[key][2] for key in changed)
            - max(after_edge[key][0] + after_edge[key][2] for key in changed)) == 144
    assert mcp("desktop_reveal", mode="off")["accepted"]
    wait_for(lambda: arranged(original))
    print("The desktop edge changed only the two primary tiles and restored both")
    fixture.send_signal(signal.SIGWINCH)

    def resized():
        current = tiles()
        return (len(current) == len(original)
                and sorted(round(current[k][2] - original[k][2]) for k in current
                           if abs(current[k][2] - original[k][2]) > 1) == [-80, 80])

    wait_for(resized)
    growing = next(k for k, frame in tiles().items() if frame[2] > original[k][2] + 1)
    x, y, width, height = original[growing]
    assert mcp("window_resize", window=growing, x=x, y=y, width=width, height=height)["accepted"]
    wait_for(lambda: arranged(original))
    print("A native 80-point resize changed one neighbor and MCP restored the split")
    report = mcp("desktop_status")
    groups = report["nativeSpaces"]
    assert set(groups) == set(report["displays"])
    active = {display: next(s for s in spaces if s["active"])
              for display, spaces in groups.items()}
    for display, space in active.items():
        assert space["workspace"] == report["displays"][display]
        windows = [w for w in report["windows"] if w["workspace"] == space["workspace"]]
        assert len(windows) == 2
        assert all(w["nativeSpace"] == space["uuid"] and w["onActiveSpace"] for w in windows)
    print(f"Matched {sum(map(len, groups.values()))} macOS desktops to {count} displays")
    fixture.send_signal(signal.SIGALRM)

    def swapped():
        current = tiles()
        return (set(current) == set(original)
                and sum(not matches(current[k], f) for k, f in original.items()) == 2
                and all(any(matches(f, a) for a in original.values()) for f in current.values()))

    wait_for(swapped)
    after = tiles()
    events = command("events", "since", "0")["events"]
    moved, = [e["arguments"][0] for e in events if e["name"] == "window.drop"]
    x, y = center(original[moved])
    assert mcp("window_drop", window=moved, x=x, y=y)["accepted"]
    wait_for(lambda: arranged(original))
    x, y = center(after[moved])
    assert command("window", "drop", moved, str(x), str(y))["accepted"]
    wait_for(lambda: arranged(after))
    print("External move, MCP and CLI swapped the same two tiles")
    owners = {w["id"]: w["workspace"] for w in report["windows"]}
    display = next(d for d, w in report["displays"].items() if w == owners[moved])
    if len(groups[display]) > 1:
        peer, = [k for k in after if k != moved and owners[k] == owners[moved]]

        def pin_or_unpin():
            fixture.send_signal(signal.SIGUSR2)
            time.sleep(0.15)
            command("desktop", "refresh")

        def pinned():
            frames = tiles()
            return (moved not in frames and len(frames) == len(after) - 1
                    and peer in frames and not matches(frames[peer], after[peer]))

        pin_or_unpin()
        wait_for(pinned)
        assert not any(w["minimized"] for w in status()["windows"])
        pin_or_unpin()
        wait_for(lambda: arranged(after))
        print("An all-desktops window left the layout and rejoined its previous tile")

    if count < 2:
        return

    before = {w["id"]: w["workspace"] for w in status()["windows"]}
    fixture.send_signal(signal.SIGUSR1)

    def crossed():
        windows = status()["windows"]
        return (len(windows) == count * 2 and all(w["atTarget"] for w in windows)
                and any(w["id"] == moved and w["workspace"] != before[moved] for w in windows))

    wait_for(crossed)
    windows = status()["windows"]
    groups = Counter(w["workspace"] for w in windows)
    assert sorted(groups.values()) == [1] + [2] * (count - 2) + [3]
    assert all(matches(w["frame"], after[w["id"]]) for w in windows if groups[w["workspace"]] == 2)
    assert not status()["error"]
    print(f"Moving a fixture window across displays reflowed just two of {count} groups")
