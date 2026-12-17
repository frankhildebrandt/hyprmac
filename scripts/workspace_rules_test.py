"""Exercise live workspace rules in the isolated helper session."""


def check_workspace_rules(command, mcp, status, wait_for, config):
    def ready():
        state = status()
        count = len(state["displays"])
        return (count > 0 and len(state["windows"]) == 2 * count and not state["error"]
                and all(w["atTarget"] and not w["minimized"] for w in state["windows"]))

    wait_for(ready)
    initial = status()
    monitors = initial["displays"]
    primary = initial["primaryDisplay"]
    assert primary in monitors and len(monitors) >= 2, "Two active desktops are required"
    home = monitors[primary]
    command("workspace", "set_rule", "probe", "portrait", "master")
    probe = status()["workspaceRules"]["probe"]
    assert not probe["pending"] and status()["displays"] == monitors
    target = probe["display"]
    if target == primary:
        target = next(key for key in monitors if key != primary)
    previous = monitors[target]

    def settled(display, active, hidden):
        state = status()
        if state["active"] != active or state["displays"][display] != active or state["error"]:
            return False
        if any(state["displays"][key] != name for key, name in monitors.items()
               if key not in (primary, target)):
            return False
        windows = state["windows"]
        return (len(windows) == len(initial["windows"])
                and {w["id"]: w["workspace"] for w in windows} == owners
                and all(w["minimized"] if w["workspace"] == hidden
                        else w["atTarget"] and not w["minimized"] for w in windows))

    owners = {w["id"]: w["workspace"] for w in initial["windows"]}
    assert list(owners.values()).count(home) == list(owners.values()).count(previous) == 2
    command("workspace", "focus", home)
    command("layout", "set", "master")
    wait_for(ready)
    config.write_text(f'workspace("{home}", {{ monitor = "{target}", layout = "dwindle" }})\n')
    wait_for(lambda: settled(target, home, previous))
    moved = mcp("desktop_status")
    assert set(moved["workspaceRules"]) == {home} and moved["layout"] == "master"
    assert moved["workspaceRules"][home]["display"] == target
    assert moved["workspaceNavigation"]["last"] == previous
    assert moved["displays"][primary] not in monitors.values()
    print("Lua moved the visible workspace and preserved the manually chosen layout")

    command("workspace", "last")
    wait_for(lambda: settled(target, previous, home))
    assert mcp("workspace_last")["accepted"]
    wait_for(lambda: settled(target, home, previous))
    assert mcp("workspace_set_rule", workspace=home, monitor="main", layout="dwindle")["accepted"]
    wait_for(lambda: settled(primary, home, None) and status()["displays"] == monitors)
    command("workspace", "clear_rule", home)
    assert not status()["workspaceRules"] and status()["layout"] == "master"
    print(f"History and temporary rule changes restored all {len(monitors)} displays")
