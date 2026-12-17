"""Exercise directional actions without sending global keyboard input."""
def check_keyboard(command, mcp, status, wait_for):
    count = len(status()["displays"])
    def settled():
        state = status()
        return (len(state["windows"]) == 2 * count and all(w["atTarget"] for w in state["windows"])
                and not state["error"])

    wait_for(settled)
    groups = {}
    for w in status()["windows"]:
        groups.setdefault(w["workspace"], []).append(w)
    source = next(pair for pair in groups.values() if pair[0]["frame"][0] != pair[1]["frame"][0])
    left, right = sorted(source, key=lambda w: w["frame"][0])
    command("window", "focus", left["id"])
    assert mcp("window_focus", window="right")["accepted"]
    assert status()["focused"] == right["id"]

    def frame(w):
        return next(v["frame"] for v in status()["windows"] if v["id"] == w["id"])

    assert mcp("window_maximize", window="focused", mode="on")["accepted"]
    wait_for(lambda: settled() and frame(right)[2] > right["frame"][2])
    enlarged = [w["id"] for w in status()["windows"] if w["maximized"]]
    assert enlarged == [right["id"]]
    assert frame(left) == left["frame"]
    command("window", "focus", "left")
    wait_for(lambda: settled() and frame(right) == right["frame"])
    assert status()["focused"] == left["id"]
    assert not any(w["maximized"] for w in status()["windows"])
    command("window", "focus", "right")
    command("window", "swap", "focused", "left")
    wait_for(lambda: settled() and frame(right) == left["frame"])
    assert frame(left) == right["frame"]
    assert status()["focused"] == right["id"]
    assert mcp("window_resize_step", window="focused", direction="right", points=40)["accepted"]
    wait_for(lambda: settled() and frame(right)[2] == left["frame"][2] + 40)
    command("window", "resize_step", "focused", "left", "40")
    wait_for(lambda: settled() and frame(right) == left["frame"])
    print("Focus, swap and reversible keyboard resize matched through CLI and MCP")

    others = [w for pair in groups.values() if pair != source for w in pair]
    if not others:
        return
    direction = "left" if min(w["frame"][0] for w in others) < left["frame"][0] else "right"
    command("window", "move_monitor", "focused", direction)
    wait_for(lambda: settled() and status()["active"] != left["workspace"]
             and frame(left)[2] > left["frame"][2])
    assert status()["focused"] == right["id"]
    print(f"Moving to an adjacent display kept the moving window focused on {count} displays")
