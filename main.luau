-- Hyprland Keybinds — launcher provider
--
-- Fetches active binds directly from Hyprland via `hyprctl binds -j`.
-- No config file parsing or Python script needed.
--
-- Type  `/binds`                   — browse all keybinds
--       `/binds super`             — filter results

-- ── Modmask → modifier names ──────────────────────────────────────────

local MODIFIERS = {
  { bit = 64, name = "SUPER" },
  { bit = 8,  name = "ALT"   },
  { bit = 4,  name = "CTRL"  },
  { bit = 1,  name = "SHIFT" },
}

local function modmaskToMods(mask)
  local parts = {}
  for _, m in ipairs(MODIFIERS) do
    if mask % (m.bit * 2) >= m.bit then
      table.insert(parts, m.name)
      mask = mask - m.bit
    end
  end
  return parts
end

-- ── Parse bind from JSON row ─────────────────────────────────────────

local function makeBind(row)
  local mods = modmaskToMods(row.modmask)
  local key = row.key or ""

  -- For workspace binds where key is empty (keycode-based),
  -- try to extract the key from the description
  if key == "" and row.description then
    local n = row.description:match("%d+")
    if n then key = n end
  end

  if key ~= "" then
    table.insert(mods, key)
  end

  local combo = table.concat(mods, "+")
  local desc = row.description or ""
  return { combo = combo, desc = desc }
end

-- ── Hidden binds ─────────────────────────────────────────────────────
-- Binds to exclude from the list (workspace numbers, hjkl, arrows).

local function isHidden(item)
  local desc = item.desc:lower()

  -- Workspace number binds: "workspace 1" / "move to workspace 1" / "move silently to workspace 1"
  if desc:match("^workspace %d+$") or desc:match("^move to workspace %d+$") or desc:match("^move silently to workspace %d+$") then
    return true
  end

  -- hjkl & arrow direction binds: "focus left" / "move window left" / "resize left (-50)" etc.
  local dirs = { "left", "right", "up", "down" }
  for _, d in ipairs(dirs) do
    if desc == "focus " .. d then return true end
    if desc:match("^move window " .. d .. "$") then return true end
    if desc:match("^resize " .. d) then return true end
  end

  -- Generic move/resize (mouse binds)
  if desc == "move window" or desc == "resize window" then return true end

  return false
end

-- ── Fetch binds ──────────────────────────────────────────────────────

local cache = nil

local function fetchBinds(text, filter, cb)
  launcher.setResults(text, {
    { id = "loading", title = "Loading keybinds…", glyph = "loader" },
  })
  noctalia.runAsync("hyprctl binds -j", function(result)
    if result.exitCode ~= 0 then
      launcher.setResults(text, {
        { id = "error", title = "hyprctl failed (exit " .. tostring(result.exitCode) .. ")",
          subtitle = result.stderr, glyph = "alert-triangle" },
      })
      return
    end

    local stdout = result.stdout
    if not stdout or stdout == "" then
      launcher.setResults(text, {
        { id = "error", title = "hyprctl returned no output", glyph = "alert-triangle" },
      })
      return
    end

    local data, err = noctalia.json.decode(stdout)
    if data == nil then
      launcher.setResults(text, {
        { id = "error", title = "Failed to parse hyprctl output", subtitle = tostring(err), glyph = "alert-triangle" },
      })
      return
    end

    -- Build items, only those with descriptions and not hidden
    local items = {}
    for _, row in ipairs(data) do
      if row.has_description and row.description and row.description ~= "" then
        local item = makeBind(row)
        if not isHidden(item) then
          table.insert(items, item)
        end
      end
    end

    -- Sort
    table.sort(items, function(a, b)
      return (a.combo .. a.desc):lower() < (b.combo .. b.desc):lower()
    end)

    -- Cache
    cache = items

    cb(text, filter, items)
  end)
end

-- ── Render ───────────────────────────────────────────────────────────

local function render(text, filter, items)
  local results = {}

  for _, item in ipairs(items) do
    local haystack = (item.combo .. " " .. item.desc):lower()
    if filter == "" or haystack:find(filter, 1, true) then
      table.insert(results, {
        id = item.combo,
        title = item.combo,
        subtitle = item.desc,
        glyph = "keyboard",
        score = 100,
      })
    end
  end

  if #results == 0 then
    local msg = filter == "" and "No keybinds found" or ('No keybinds matching "' .. filter .. '"')
    table.insert(results, {
      id = "empty",
      title = msg,
      subtitle = "Showing " .. tostring(#items) .. " keybinds",
      glyph = "search",
    })
  end

  launcher.setResults(text, results)
end

-- ── onQuery ──────────────────────────────────────────────────────────

function onQuery(text)
  local filter = text:lower():gsub("^%s+", ""):gsub("%s+$", "")

  -- Use cache if available (fresh for the session)
  if cache then
    render(text, filter, cache)
    return
  end

  -- First call — fetch from Hyprland
  fetchBinds(text, filter, function(t, f, items)
    render(t, f, items)
  end)
end

-- ── onActivate ───────────────────────────────────────────────────────

function onActivate(id)
  if id == "loading" or id == "error" or id == "empty" then return end
  noctalia.copyToClipboard(id, "text/plain")
  noctalia.notify("Keybind", "Copied " .. id .. " to clipboard")
end

-- ── onIpc ────────────────────────────────────────────────────────────

function onIpc(event, payload)
  if event == "refresh" then cache = nil end
end
