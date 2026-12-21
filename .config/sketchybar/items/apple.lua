local colors = require("colors")
local glow = require("helpers.glow")
local icons = require("icons")
local settings = require("settings")

-- Padding item required because of bracket. Named: it is the left anchor
-- of the backdrop bracket (items/backdrop.lua).
sbar.add("item", "edge.left", { width = 5 })

local glow_group = glow.open("left")

local apple = sbar.add("item", {
  icon = {
    font = { size = 16.0 },
    string = icons.apple,
    padding_right = 8,
    padding_left = 8,
  },
  label = { drawing = false },
  background = {
    color = colors.bg2,
    border_color = colors.black,
    border_width = 1
  },
  padding_left = 1,
  padding_right = 1,
  click_script = "$CONFIG_DIR/helpers/menus/bin/menus -s 0"
})

glow.close(glow_group, { apple.name }, colors.glow.apple)

-- Padding item required because of bracket
sbar.add("item", { width = 7 })
