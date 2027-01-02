#!/usr/bin/env python3
"""Keys sheet data: the LIVE Hyprland binds, grouped into four columns.

Every hl.bind carries a description; this maps descriptions to groups and
short labels, folds the per-key families (workspace numbers, H/J/K/L) into
one row each, and puts anything it does not know under "More" so a new bind
still shows up.
"""
import json
import re
import subprocess
import sys

MODS = [(4, "Ctrl"), (8, "Alt"), (1, "Shift"), (64, "Super")]
KEYS = {"XF86Sleep": "F11", "XF86TouchpadToggle": "F10", "slash": "/", "mouse:272": "Drag", "mouse:273": "Right drag", "XF86Launch1": "ROG", "XF86Launch3": "Aura", "XF86Launch4": "Fan"}
# keys that send their own modifiers: the cap replaces the whole combo
CODES = {201: "Copilot"}
# a lone modifier tap: the modifier cap alone says it
TAPS = {"Super_L"}
OR = "or"
# top-row keys that need Fn on the G14
FN_KEYS = {"XF86Sleep", "XF86TouchpadToggle"}
MAX_COMBOS = 2

# (pattern on the description, row label, key cap that replaces the family)
FAMILIES = [
    (r"Go to workspace \d+", "Go to workspace", "1-0"),
    (r"Move window to workspace \d+", "Move window there", "1-0"),
    (r"Focus (left|down|up|right)", "Focus a neighbour", "Arrows"),
    (r"Move window (left|down|up|right)", "Move window", "Arrows"),
    (r"Make window (narrower|taller|shorter|wider)", "Resize window", "Arrows"),
    (r"(Next|Previous) workspace", "Next or previous", "Scroll"),
]
LABELS = {
    "Open terminal": "Terminal",
    "Claude (Copilot key)": "Claude",
    "Move window to scratchpad": "Move to scratchpad",
    "Force close a frozen window": "Force close window",
    "Drag to move window": "Move with the mouse",
    "Drag to resize window": "Resize with the mouse",
}
COLUMNS = [
    ("Open", ["App launcher", "Terminal", "File manager", "Claude", "Quick settings", "Settings", "Wi-Fi menu", "Bluetooth menu",
              "Calendar and notifications",
              "Clipboard history", "Pick wallpaper", "Pick a color", "Dictate (hold)", "Game overlay", "Show keybinds"]),
    ("Windows", ["Close window", "Force close window", "Maximize window", "Fullscreen window", "Float or tile window", "Swap with master",
                 "Next window", "Previous window", "Focus a neighbour", "Move window", "Resize window",
                 "Move with the mouse", "Resize with the mouse"]),
    ("Workspaces", ["Go to workspace", "Move window there", "Next or previous",
                    "Show or hide scratchpad", "Move to scratchpad"]),
    ("Screen", ["Display mode", "Screenshot", "Quick screenshot", "Screenshot the screen",
                "Lock screen", "Touchpad on or off", "Next power profile", "Next keyboard color", "Game mode", "TV mode on or off", "Away mode on or off", "Reload Hyprland config"]),
]


# The controller sheet (`keys-data.py pad`, opened from the Home menu): kw-pad-desktop's buttons, kept in step with its
# docstring by hand. Each row: (what it does, caps); "or" between two ways in.
PAD = [
    [("Desktop", [
        ("Move the pointer", ["Left stick"]),
        ("Scroll", ["Right stick"]),
        ("Click, hold to drag", ["A"]),
        ("Right click", ["X"]),
        ("Middle click", ["R3"]),
        ("Escape, go back", ["B"]),
        ("Close window", ["Back", "B"]),
        ("Enter", ["Start"]),
        ("Arrow keys", ["D-pad"]),
        ("App launcher", ["Back"]),
        ("On-screen keyboard", ["Y"]),
        ("Dictate: hold, speak, let go", ["Back", "X"]),
        ("Volume down, up", ["LT", "RT"]),
        ("Play or pause", ["L3"]),
    ])],
    [("Home menu", [
        ("Open or close it", ["Hold Back"]),
        ("Move between tiles", ["D-pad"]),
        ("Pick", ["A"]),
        ("Close", ["B"]),
    ]), ("Steam and workspaces", [
        ("Big Picture", ["Home"]),
        ("Leave Big Picture", ["Hold Home"]),
        ("Previous, next workspace", ["LB", "RB"]),
    ])],
    [("When something holds the pad", [
        ("Display mode", ["Back", "Start 1s"]),
        ("Take over from a game", ["Back", "Home"]),
    ]), ("File manager", [
        ("Select a file", ["D-pad"]),
        ("Move it to the trash", ["X"]),
        ("Open the trash, go back", ["Start"]),
        ("In the trash: delete for good", ["Hold X"]),
        ("In the trash: empty it", ["Hold Start"]),
    ]), ("Lock screen", [
        ("Unlock, no password", ["Hold Home"]),
        ("Type the password instead", ["Y"]),
        ("Send the password", ["Start"]),
    ])],
    [("Keyboard open", [
        ("Move between keys", ["D-pad"]),
        ("Type the key", ["A"]),
        ("Backspace", ["B"]),
        ("Space", ["X"]),
        ("Enter", ["Start"]),
        ("Shift", ["LB"]),
        ("Take the first suggestion", ["RB"]),
        ("Close the keyboard", ["Y"]),
    ])],
]


def pad() -> None:
    print(json.dumps([{"groups": [{"title": t, "rows": [{"desc": d, "keys": k} for d, k in rows]} for t, rows in col]}
                      for col in PAD]))


def main() -> None:
    if sys.argv[1:] == ["pad"]:
        pad()
        return
    binds = json.loads(subprocess.run(["hyprctl", "binds", "-j"], capture_output=True, text=True).stdout or "[]")
    rows: dict[str, list[str]] = {}
    combos: dict[str, list[list[str]]] = {}
    for b in binds:
        key = b["key"]
        if key.startswith("XF86") and key not in KEYS:
            continue  # the keys print their own job
        desc = b["description"] if b.get("has_description") else "(no description)"
        caps = [name for bit, name in MODS if b["modmask"] & bit]
        if b.get("keycode") in CODES:
            caps, key = [], CODES[b["keycode"]]
        for pattern, label, cap in FAMILIES:
            if re.fullmatch(pattern, desc):
                desc, key = label, cap
                break
        else:
            desc = LABELS.get(desc, desc)
            key = KEYS.get(key, key)
        if key == "S" and {"Super", "Shift"} <= set(caps) and len(caps) > 2:
            caps, key = [c for c in caps if c not in ("Super", "Shift")] + ["Fn"], "F6"  # the snip key sends Super+Shift+S
        if b["key"] in FN_KEYS:
            caps = caps + ["Fn"]
        combo = caps if key in TAPS else caps + [key]
        if key == "S" and caps == ["Shift", "Super"]:
            combos.setdefault(desc, []).append(["Fn", "F6"])  # the snip key itself
        if key == "P" and caps == ["Super"]:
            combos.setdefault(desc, []).append(["Fn", "F9"])  # the display key sends Super+P
        if combo not in combos.setdefault(desc, []):
            combos[desc].append(combo)
    # a bind with a second way in (Super and the older ALT/Ctrl+Shift keys) lists both
    for desc, found in combos.items():
        rows[desc] = [cap for i, c in enumerate(found[:MAX_COMBOS]) for cap in ([OR] if i else []) + c]

    columns = []
    for title, wanted in COLUMNS:
        found = [{"desc": d, "keys": rows.pop(d)} for d in wanted if d in rows]
        columns.append({"groups": [{"title": title, "rows": found}]})
    if rows:
        more = [{"desc": d, "keys": k} for d, k in rows.items()]
        columns[2]["groups"].append({"title": "More", "rows": more})
    print(json.dumps(columns))


if __name__ == "__main__":
    main()
