#!/usr/bin/env bash
set -euo pipefail

# Applies macOS Rex app preferences and custom themes without tracking raw plist state.

DOMAIN="com.superlogical.rex"
DEFAULT_DARK="Desert"
RESTART_REX=0

usage() {
    cat <<'EOF'
Usage: setup-rex-macos.sh [--theme desert|gruvbox] [--restart]

Applies Rex macOS preferences (themes, font, bold-bright colors, layout)
and symlinks the bundled rex CLI into ~/.local/bin/rex.

  --theme NAME  dark theme to select: desert (default) or gruvbox
  --restart     quit Rex before writing prefs and relaunch it after
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --theme)
            if [[ $# -lt 2 ]]; then
                echo "error: --theme requires a value (desert or gruvbox)" >&2
                exit 1
            fi
            case "$2" in
                desert|Desert) DEFAULT_DARK="Desert" ;;
                gruvbox|Gruvbox) DEFAULT_DARK="Gruvbox Dark" ;;
                *)
                    echo "error: unknown theme '$2' (expected desert or gruvbox)" >&2
                    exit 1
                    ;;
            esac
            shift 2
            ;;
        --restart)
            RESTART_REX=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "error: unknown argument '$1'" >&2
            usage >&2
            exit 1
            ;;
    esac
done

if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "error: this script only applies macOS Rex preferences" >&2
    exit 1
fi

find_rex_app() {
    if [[ -d "/Applications/Rex.app" ]]; then
        echo "/Applications/Rex.app"
    elif [[ -d "/Applications/Rex Beta.app" ]]; then
        echo "/Applications/Rex Beta.app"
    fi
}

REX_APP="$(find_rex_app)"
RUNNING_NAME=""
if pgrep -xq "Rex"; then
    if [[ -n "$REX_APP" ]]; then
        RUNNING_NAME="$(basename "$REX_APP" .app)"
    else
        RUNNING_NAME="Rex Beta"
    fi
fi

if [[ -n "$RUNNING_NAME" ]]; then
    if [[ "$RESTART_REX" -eq 1 ]]; then
        osascript -e "tell application \"$RUNNING_NAME\" to quit" || true
        sleep 1
    else
        echo "error: $RUNNING_NAME is running; quit it first or re-run with --restart" >&2
        exit 1
    fi
fi

python3 - "$DOMAIN" "$DEFAULT_DARK" <<'PY'
import json
import os
import plistlib
import subprocess
import sys
import time
import uuid

domain = sys.argv[1]
default_dark_name = sys.argv[2]

THEMES = [
    {
        "name": "Desert",
        "appearance": "dark",
        "background": "#333333",
        "foreground": "#ffffff",
        "cursor": "#00ff00",
        "cursor_text": "#000000",
        "selection_bg": "#b5d5ff",
        "selection_fg": "#000000",
        "ansi": [
            "#4d4d4d", "#ff2b2b", "#98fb98", "#f0e68c",
            "#cd853f", "#ffdead", "#ffa0a0", "#f5deb3",
            "#626262", "#ff5555", "#55ff55", "#ffff55",
            "#87ceff", "#ff55ff", "#ffd700", "#ffffff",
        ],
    },
    {
        "name": "Gruvbox Dark",
        "appearance": "dark",
        "background": "#282828",
        "foreground": "#ebdbb2",
        "cursor": "#ebdbb2",
        "cursor_text": "#282828",
        "selection_bg": "#665c54",
        "selection_fg": "#ebdbb2",
        "ansi": [
            "#282828", "#cc241d", "#98971a", "#d79921",
            "#458588", "#b16286", "#689d6a", "#a89984",
            "#928374", "#fb4934", "#b8bb26", "#fabd2f",
            "#83a598", "#d3869b", "#8ec07c", "#ebdbb2",
        ],
    },
    {
        "name": "Gruvbox Light",
        "appearance": "light",
        "background": "#fbf1c7",
        "foreground": "#3c3836",
        "cursor": "#3c3836",
        "cursor_text": "#fbf1c7",
        "selection_bg": "#3c3836",
        "selection_fg": "#fbf1c7",
        "ansi": [
            "#fbf1c7", "#cc241d", "#98971a", "#d79921",
            "#458588", "#b16286", "#689d6a", "#7c6f64",
            "#928374", "#9d0006", "#79740e", "#b57614",
            "#076678", "#8f3f71", "#427b58", "#3c3836",
        ],
    },
]


def srgb(r, g, b):
    return {
        "red": r / 255.0,
        "green": g / 255.0,
        "blue": b / 255.0,
        "alpha": 1,
        "colorSpace": "srgb",
    }


def hex_to_srgb(value):
    h = value.lstrip("#")
    return srgb(int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def xterm_256_base():
    # indices 16..255 follow the standard xterm 6x6x6 cube + 24-step grayscale ramp
    levels = [0, 95, 135, 175, 215, 255]
    base = {}
    for idx in range(16, 232):
        n = idx - 16
        r = levels[n // 36]
        g = levels[(n // 6) % 6]
        b = levels[n % 6]
        base[str(idx)] = srgb(r, g, b)
    for idx in range(232, 256):
        v = 8 + 10 * (idx - 232)
        base[str(idx)] = srgb(v, v, v)
    return base


def load_existing_themes(plist_path):
    if not os.path.exists(plist_path):
        return []
    with open(plist_path, "rb") as f:
        prefs = plistlib.load(f)
    raw = prefs.get("Workspace.customThemes")
    if not isinstance(raw, bytes):
        return []
    return json.loads(raw.decode("utf-8"))


plist_path = os.path.expanduser(f"~/Library/Preferences/{domain}.plist")
existing = load_existing_themes(plist_path)
existing_ids = {}
for item in existing:
    name = item.get("name")
    if name and item.get("id"):
        existing_ids[name] = item["id"]

managed_names = {t["name"] for t in THEMES}
kept = [t for t in existing if t.get("name") not in managed_names]

# reuse existing IDs so running this script again does not duplicate theme entries
palette_base = xterm_256_base()
apple_ts = time.time() - 978307200.0
ids_by_name = {}

for spec in THEMES:
    name = spec["name"]
    if name in existing_ids:
        theme_id = existing_ids[name]
    else:
        theme_id = f"custom-{str(uuid.uuid4()).upper()}"
    ids_by_name[name] = theme_id
    kept.append({
        "id": theme_id,
        "name": name,
        "appearance": spec["appearance"],
        "createdAt": apple_ts,
        "source": {"ghosttyMigration": {"themeName": name}},
        "palette": {
            "background": hex_to_srgb(spec["background"]),
            "foreground": hex_to_srgb(spec["foreground"]),
            "cursor": hex_to_srgb(spec["cursor"]),
            "cursorText": hex_to_srgb(spec["cursor_text"]),
            "selectionBackground": hex_to_srgb(spec["selection_bg"]),
            "selectionForeground": hex_to_srgb(spec["selection_fg"]),
            "ansi": [hex_to_srgb(c) for c in spec["ansi"]],
            "paletteBase": palette_base,
            "paletteOverrides": {},
            "paletteGenerate": False,
            "paletteHarmonious": False,
        },
    })

raw_hex = json.dumps(kept, separators=(",", ":")).encode("utf-8").hex()
subprocess.check_call(["defaults", "write", domain, "Workspace.customThemes", "-data", raw_hex])
subprocess.check_call(["defaults", "write", domain, "Workspace.darkThemeID", "-string", ids_by_name[default_dark_name]])
subprocess.check_call(["defaults", "write", domain, "Workspace.lightThemeID", "-string", ids_by_name["Gruvbox Light"]])
PY

defaults write "$DOMAIN" Workspace.appearance -string "dark"
defaults write "$DOMAIN" Workspace.interfaceStyle -string "useTheme"
defaults write "$DOMAIN" Workspace.terminalFontName -string "Ioskeley Mono Term"
defaults write "$DOMAIN" Workspace.terminalFontPointSize -float 16
defaults write "$DOMAIN" Workspace.terminalBoldBrightColors -bool true
defaults write "$DOMAIN" Workspace.sidebarPosition -string "right"
defaults write "$DOMAIN" Workspace.tabStyle -string "horizontal"
defaults write "$DOMAIN" Workspace.inactivePaneFadeMode -string "both"

if [[ -n "$REX_APP" ]]; then
    REX_CLI="$REX_APP/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex"
    if [[ -x "$REX_CLI" ]]; then
        mkdir -p "$HOME/.local/bin"
        ln -sf "$REX_CLI" "$HOME/.local/bin/rex"
    fi
fi

if [[ -n "$RUNNING_NAME" && "$RESTART_REX" -eq 1 ]]; then
    open -g -a "$RUNNING_NAME"
fi

echo "Applied Rex macOS settings (dark theme: $DEFAULT_DARK)."
