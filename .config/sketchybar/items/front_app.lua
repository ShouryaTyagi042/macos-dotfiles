local colors = require("colors")
local settings = require("settings")

local front_app = sbar.add("item", "front_app", {
  display = "active",
  icon = { drawing = false },
  label = {
    color = colors.glow.front_app,
    font = {
      style = settings.font.style_map["Black"],
      size = 12.0,
    },
  },
  updates = true,
})

front_app:subscribe("front_app_switched", function(env)
  -- Drop the new name in from slightly above and let it settle
  front_app:set({ label = { string = env.INFO, y_offset = 8 } })
  sbar.animate("tanh", 15, function()
    front_app:set({ label = { y_offset = 0 } })
  end)
end)

front_app:subscribe("mouse.clicked", function(env)
  sbar.trigger("swap_menus_and_spaces")
end)
