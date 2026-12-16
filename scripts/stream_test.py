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
