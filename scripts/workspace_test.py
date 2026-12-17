"""Verify workspace navigation with two helper windows on the primary display."""


def check_workspaces(command, mcp, status, wait_for):
    def paired():
        windows = status()["windows"]
        return len(windows) == 2 and all(w["atTarget"] and not w["minimized"] for w in windows)

    wait_for(paired)
    left, right = status()["windows"]
    command("window", "focus", left["id"])
    initial = status()
    home = initial["active"]
    monitor = next(key for key, name in initial["displays"].items() if name == home)

    def settled(workspace, focused):
        state = status()
        if state["displays"] != {**initial["displays"], monitor: workspace}:
            return False
        if state["active"] != workspace or state["focused"] != focused or state["error"]:
            return False
        windows = state["windows"]
        return len(windows) == 2 and all(
            (not w["minimized"] and w["atTarget"]) if w["id"] == focused else w["minimized"]
            for w in windows
        )

    command("window", "move", right["id"], "code")
    wait_for(lambda: settled(home, left["id"]))
    command("workspace", "focus", "blank")
    wait_for(lambda: settled("blank", ""))
    assert mcp("desktop_status")["workspaceNavigation"] == {
        "next": "code", "previous": home, "last": home,
    }
    command("workspace", "next")
    wait_for(lambda: settled("code", right["id"]))
    assert mcp("workspace_last")["accepted"]
    wait_for(lambda: settled("blank", ""))
    assert mcp("workspace_previous")["accepted"]
    wait_for(lambda: settled(home, left["id"]))
    command("workspace", "previous")
    wait_for(lambda: settled("code", right["id"]))
    assert mcp("workspace_next")["accepted"]
    wait_for(lambda: settled(home, left["id"]))
    command("window", "move", right["id"], home)
    wait_for(paired)
    print("Workspace cycling, last, focus and AX visibility matched through CLI and MCP")
