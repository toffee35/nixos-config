"""Keep picture-in-picture windows on whatever workspace is focused.

niri has no sticky windows, so this listens to its event stream and, every
time another workspace gets focus, moves each matching window there without
taking focus. Windows are matched by title (regex given as argv[1]).
"""

import json
import re
import subprocess
import sys

NIRI = sys.argv[2] if len(sys.argv) > 2 else "niri"
pattern = re.compile(sys.argv[1])

windows: dict[int, dict] = {}
workspaces: dict[int, dict] = {}


def is_pip(window: dict) -> bool:
    return bool(pattern.search(window.get("title") or ""))


def follow(workspace_id: int) -> None:
    target = workspaces.get(workspace_id)
    if target is None:
        return
    target_output = target.get("output")
    for window in list(windows.values()):
        if is_pip(window) and window.get("workspace_id") != workspace_id:
            cur_ws = workspaces.get(window.get("workspace_id"))
            if target_output and cur_ws is not None and cur_ws.get("output") != target_output:
                subprocess.run(
                    [NIRI, "msg", "action", "move-window-to-monitor",
                     "--id", str(window["id"]), target_output],
                    check=False,
                )
            subprocess.run(
                [NIRI, "msg", "action", "move-window-to-workspace",
                 "--window-id", str(window["id"]), "--focus", "false",
                 str(target["idx"])],
                check=False,
            )


def main() -> None:
    stream = subprocess.Popen(
        [NIRI, "msg", "--json", "event-stream"],
        stdout=subprocess.PIPE,
        text=True,
    )
    assert stream.stdout is not None
    for line in stream.stdout:
        try:
            event = json.loads(line)
        except json.JSONDecodeError:
            continue
        if "WorkspacesChanged" in event:
            workspaces.clear()
            for ws in event["WorkspacesChanged"]["workspaces"]:
                workspaces[ws["id"]] = ws
        elif "WindowsChanged" in event:
            windows.clear()
            for win in event["WindowsChanged"]["windows"]:
                windows[win["id"]] = win
        elif "WindowOpenedOrChanged" in event:
            win = event["WindowOpenedOrChanged"]["window"]
            windows[win["id"]] = win
        elif "WindowClosed" in event:
            windows.pop(event["WindowClosed"]["id"], None)
        elif "WorkspaceActivated" in event:
            activated = event["WorkspaceActivated"]
            if activated.get("focused"):
                follow(activated["id"])
    sys.exit(stream.wait())


if __name__ == "__main__":
    main()
