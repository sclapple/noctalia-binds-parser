-- Keybind Parser — bar widget
--
-- Shows a keyboard icon. Click to open the launcher with /binds pre-filled.

barWidget.setGlyph("keyboard")
barWidget.setTooltip("Browse keybinds")

function onClick()
  noctalia.runAsync('noctalia msg panel-toggle launcher "/binds"')
end
