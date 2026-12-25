"""Keep picture-in-picture windows on whatever workspace is focused.

niri has no sticky windows, so this listens to its event stream and, every
time another workspace gets focus, moves each matching window there without
taking focus. Windows are matched by title (regex given as argv[1]).

Reads the event stream directly from $NIRI_SOCKET instead of `niri msg
event-stream` so unknown event variants from a newer/older running compositor
(e.g. right after `nixos-rebuild switch` before logging out) never crash it.
"""

import json
import os
import re
import socket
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
    sock_path = os.environ["NIRI_SOCKET"]
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
        sock.connect(sock_path)
        sock.sendall(b'"EventStream"\n')
        for line in sock.makefile("r", encoding="utf-8"):
            try:
                event = json.loads(line)
            except json.JSONDecodeError:
                continue
            if not isinstance(event, dict):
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
    sys.exit(1)


if __name__ == "__main__":
    main()
