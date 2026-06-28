# AGENT.md — noctalia-binds-parser

This file is for future AI agents that may be asked to update or maintain this plugin. It describes the architecture, design decisions, and known gotchas.

## Overview

A Noctalia v5 plugin with two entries:

1. **Launcher provider** (`main.luau`, prefix `/binds`) — browse Hyprland keybinds in the launcher
2. **Bar widget** (`widget.luau`) — keyboard icon; click opens launcher with `/binds`

The plugin does **not** read config files. It queries the running compositor via `hyprctl binds -j`.

## Architecture

### Data flow

```
User types /binds
  → onQuery(text) called by Noctalia
    → fetches via noctalia.runAsync("hyprctl binds -j", callback)
      → callback receives { exitCode, stdout, stderr, ... }
        → noctalia.json.decode(stdout) to parse JSON array
          → makeBind(row) converts JSON row → { combo, desc }
            → isHidden(item) filters out workspace/hjkl/arrow binds
              → render(text, filter, items) displays in launcher
```

### makeBind(row)

- Extracts `modmask` (bitfield) → modifier names via `modmaskToMods()`
  - Bit 64 = SUPER, Bit 8 = ALT, Bit 4 = CTRL, Bit 1 = SHIFT
- Extracts `key` from JSON row
- If key is empty (workspace binds use keycodes), tries to extract a number from the description as fallback
- Combines modifiers + key with `+` separator

### isHidden(item)

Filters out these binds based on description patterns:

- `workspace N`, `move to workspace N`, `move silently to workspace N`
- `focus left/right/up/down`
- `move window left/right/up/down`
- `resize left/right/up/down` (with +/-N)
- `move window`, `resize window` (generic mouse binds)

### Caching

Results are cached in a module-level `cache` variable for the session lifetime. A single fetch happens on first `/binds` query; subsequent queries use the cache immediately.

Send IPC event `refresh` to clear the cache: `noctalia msg plugin damieon/keybind-parser:binds refresh`

## Important notes for future updates

### API constraints (Luau sandbox)

Noctalia's Luau runtime is a **restricted sandbox**. These standard Lua functions are NOT available:

- `os.clock()` — use `tonumber(noctalia.formatTime("%s"))` instead
- `io.*` — use `noctalia.readFile()` / `noctalia.writeFile()` instead
- `dofile()` / `loadfile()` — not available

### noctalia.json.decode return convention

`noctalia.json.decode(str)` returns `value, nil` on success and `nil, err` on error. Always use:

```lua
local data, err = noctalia.json.decode(stdout)
if data == nil then
  -- handle error: err is the error message
end
```

### runAsync callback

`noctalia.runAsync(cmd, cb)` — `cmd` is a **shell command string** (not a table). The callback receives:

```lua
{
  exitCode = 0,
  stdout = "...",
  stderr = "...",
  timedOut = false,
  stdoutTruncated = false,
  stderrTruncated = false,
}
```

### Modmask values

These are the standard Hyprland modmask bit values. They may differ from X11 modifiers:

| Bit | Value | Modifier |
|-----|-------|----------|
| 0   | 1     | SHIFT    |
| 2   | 4     | CTRL     |
| 3   | 8     | ALT      |
| 6   | 64    | SUPER    |

### onQuery text parameter

The `text` parameter in `onQuery(text)` is everything **after** the prefix (e.g., `/binds` prefix stripped). Leading spaces are preserved — always trim before processing.

### launcher.setResults query parameter

The `query` argument to `launcher.setResults(query, results)` must **exactly match** the `text` from `onQuery`. This ensures late results map to the correct query.

### Testing the plugin

After making changes, reload with:

```bash
noctalia msg config-reload
```

To check if the plugin loaded, look for the version in the plugin list:

```bash
noctalia msg plugin list
```

### Known quirks

- Workspace binds use keycodes in the Lua config (`code:10` for key `1`), so `hyprctl` returns `key=""` for those. The plugin extracts the number from the description as a workaround.
- The modmask → modifier order in `MODIFIERS` table determines display order. SUPER is put first, matching typical Hyprland convention.
