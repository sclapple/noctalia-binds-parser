# noctalia-bind-parser

A Noctalia v5 plugin that lets you browse all active Hyprland keybinds from the launcher.

## ⚠️ WARNING: HEAVILY VIBE CODED

This plugin was created entirely by an AI agent during a single coding session. I do not make any promises about this running on anyone else's machine. **I made this solely for my use, on my own machines.**

If you choose to use this:
- It's on you, not me.
- This could have memory leaks out the wazoo for all I know.
- It might eat your homework, set your bar on fire, or make your keybinds file for divorce.
- There are zero tests, zero QA, zero guarantees.

Consider yourself warned.

## What it does

Type `/binds` in the Noctalia launcher to see all your Hyprland keybinds with their descriptions. Select any result to copy the key combo to your clipboard.

There's also a bar widget (keyboard icon) that opens the launcher with `/binds` pre-filled.

## How it works

The plugin queries **the running Hyprland compositor** directly via `hyprctl binds -j`, which returns all active binds as JSON. It does not parse any config files, so it works regardless of whether you use Lua configs, `.conf` files, or any other Hyprland configuration method.

Key features:
- Reads live state from Hyprland (not config files)
- Parses modmask bitfields to display human-readable modifier names
- Filters out workspace number binds, hjkl movement, and arrow key repeats
- Caches results in memory for the session
- Click any result to copy the key combo to clipboard

## Installation

```bash
# Clone into Noctalia's built-in plugin directory
git clone https://github.com/sclapple/noctalia-bind-parser.git \
  ~/.local/share/noctalia/plugins/keybind-parser

# Enable the plugin
echo 'enabled = ["damieon/keybind-parser"]' >> ~/.config/noctalia/plugins.toml

# Reload Noctalia
noctalia msg config-reload
```

## Usage

- **Launcher**: Type `/binds` in the Noctalia launcher, then filter by typing any search term
- **Bar widget**: Add `damieon/keybind-parser:bar` to your bar via Settings → Bar → Add widget
- **Keybind**: The author also binds `SUPER+ALT+K` to `noctalia msg panel-toggle launcher "/binds"`

## Files

| File | Purpose |
|------|---------|
| `plugin.toml` | Manifest — defines the launcher provider and bar widget entries |
| `main.luau` | Launcher provider — fetches binds via `hyprctl binds -j`, parses JSON, displays results |
| `widget.luau` | Bar widget — keyboard icon that opens the launcher with `/binds` |

## Dependencies

- Noctalia v5+
- `hyprctl` (ships with Hyprland)
