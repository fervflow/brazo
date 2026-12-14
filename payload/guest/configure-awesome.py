#!/usr/bin/env python3
"""Patch an AwesomeWM rc.lua for brazo in an idempotent way.

It does not replace the user's config. It sets the theme include, the terminal,
the DPI helper, a touch-friendly bar/titlebar, a few launchers and the autostart
hook, using marked blocks where possible.
"""

from __future__ import annotations

import argparse
import re
import shutil
import sys
import time
from pathlib import Path


KEY_BLOCK = """-- >>> brazo keybindings >>>
globalkeys = gears.table.join(globalkeys,
    awful.key({ modkey }, "d", function() awful.spawn("rofi -show drun -show-icons") end,
              { description = "app launcher (rofi)", group = "launcher" }),
    awful.key({ modkey }, "r", function() awful.spawn("rofi -show drun -show-icons") end,
              { description = "app launcher (Alt+r)", group = "launcher" }),
    awful.key({ modkey, "Shift" }, "d", function() awful.spawn("rofi -show run") end,
              { description = "run command", group = "launcher" }),
    awful.key({ modkey, "Shift" }, "w", function() awful.spawn("rofi -show window") end,
              { description = "window switcher", group = "launcher" }),
    awful.key({ modkey, "Shift" }, "x", function() awful.spawn("rofi -show ssh") end,
              { description = "SSH hosts", group = "launcher" }),
    awful.key({ modkey }, "e", function() awful.spawn("pcmanfm") end,
              { description = "file manager", group = "launcher" }),
    awful.key({ modkey }, "t", function() awful.spawn(terminal) end,
              { description = "terminal", group = "launcher" }),
    awful.key({ modkey, "Shift" }, "Return", function() awful.spawn("xfce4-terminal") end,
              { description = "fallback terminal", group = "launcher" }),
    awful.key({ modkey, "Shift" }, "s", function() awful.spawn(terminal .. " -e brazo-settings") end,
              { description = "brazo settings", group = "brazo" })
)
-- <<< brazo keybindings <<<"""

KEY_BLOCK_RE = re.compile(
    r"-- >>> brazo keybindings >>>.*?-- <<< brazo keybindings <<<",
    re.S,
)

AUTOSTART_BLOCK = """-- >>> brazo autostart >>>
awful.spawn.with_shell("~/.config/awesome/autostart.sh")
-- <<< brazo autostart <<<"""


def backup(path: Path) -> Path:
    dest = path.with_name(path.name + ".brazo-backup-" + time.strftime("%Y%m%d-%H%M%S"))
    shutil.copy2(path, dest)
    return dest


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Patch AwesomeWM rc.lua for brazo")
    parser.add_argument("--file", required=True, type=Path)
    args = parser.parse_args(argv)

    path = args.file
    if not path.is_file():
        print(f"configure-awesome: not found: {path}", file=sys.stderr)
        return 1

    original = path.read_text(encoding="utf-8")
    text = original

    text = re.sub(
        r'(?m)^(\s*)beautiful\.init\([^\n]*\)\s*$',
        r'\1beautiful.init(gears.filesystem.get_configuration_dir() .. "theme.lua")',
        text,
        count=1,
    )

    text = re.sub(
        r'(?m)^(\s*)terminal\s*=\s*"[^"]*"',
        r'\1terminal = os.getenv("BRAZO_TERMINAL") or "kitty"',
        text,
        count=1,
    )

    text = re.sub(
        r'(?m)^(\s*)modkey\s*=\s*"[^"]*"',
        r'\1modkey = "Mod1"',
        text,
        count=1,
    )

    if 'local dpi = require("beautiful.xresources").apply_dpi' not in text:
        text = re.sub(
            r'(?m)^(local beautiful = require\("beautiful"\)\s*)$',
            r'\1\nlocal dpi = require("beautiful.xresources").apply_dpi',
            text,
            count=1,
        )

    text = text.replace(
        'awful.wibar({ position = "top", screen = s })',
        'awful.wibar({ position = "top", screen = s, height = dpi(36) })',
    )
    text = text.replace(
        "awful.titlebar(c) :",
        "awful.titlebar(c, { size = dpi(36) }) :",
    )

    if KEY_BLOCK_RE.search(text):
        text = KEY_BLOCK_RE.sub(KEY_BLOCK, text, count=1)
    elif "root.keys(globalkeys)" in text:
        text = text.replace("root.keys(globalkeys)", KEY_BLOCK + "\n\nroot.keys(globalkeys)", 1)
    else:
        text = text.rstrip() + "\n\n" + KEY_BLOCK + "\n"

    if "-- >>> brazo autostart >>>" not in text:
        text = text.rstrip() + "\n\n" + AUTOSTART_BLOCK + "\n"

    if text == original:
        print(f"configure-awesome: unchanged {path}")
        return 0

    saved = backup(path)
    path.write_text(text, encoding="utf-8")
    print(f"configure-awesome: updated {path}")
    print(f"configure-awesome: backup {saved}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
