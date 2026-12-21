local icons = require("icons")
local colors = require("colors")
local settings = require("settings")

-- Shows whether Bluetooth headphones (anything connected that speaks A2DP, or
-- that macOS classes as headphones/headset) are connected, plus their battery.
-- system_profiler -json is parsed into a Lua table by sbar.exec.

local popup_width = 220

local headphones = sbar.add("item", "widgets.headphones", {
  position = "right",
  icon = {
    string = icons.headphones,
    color = colors.grey,
    font = {
      style = settings.font.style_map["Regular"],
      size = 16.0,
    },
  },
  label = {
    drawing = false,
    max_chars = 16,
  },
  update_freq = 10,
  popup = { align = "center" },
})

sbar.add("bracket", "widgets.headphones.bracket", { headphones.name }, {
  background = { color = colors.bg1 },
})

sbar.add("item", "widgets.headphones.padding", {
  position = "right",
  width = settings.group_paddings,
})

local device_name = sbar.add("item", {
  position = "popup." .. headphones.name,
  width = popup_width,
  align = "center",
  icon = { drawing = false },
  label = { string = "No headphones connected" },
})

local function is_audio_device(info)
  if type(info) ~= "table" then return false end
  local kind = info.device_minorType or ""
  local services = info.device_services or ""
  return kind == "Headphones" or kind == "Headset" or services:find("A2DP") ~= nil
end

local function find_connected(data)
  if type(data) ~= "table" or type(data.SPBluetoothDataType) ~= "table" then
    return nil
  end
  for _, controller in ipairs(data.SPBluetoothDataType) do
    for _, entry in ipairs(controller.device_connected or {}) do
      for name, info in pairs(entry) do
        if is_audio_device(info) then
          -- AirPods report left/right/case instead of a single "main" level
          local battery = info.device_batteryLevelMain
            or info.device_batteryLevelLeft
            or info.device_batteryLevelRight
          return { name = name, battery = battery }
        end
      end
    end
  end
  return nil
end

local function update()
  sbar.exec("system_profiler SPBluetoothDataType -json 2>/dev/null", function(data)
    local device = find_connected(data)
    if device then
      headphones:set({
        icon = { color = colors.blue },
        label = {
          drawing = true,
          string = device.name,
          color = colors.white,
        },
      })
      device_name:set({
        label = device.name .. (device.battery and ("  " .. device.battery) or ""),
      })
    else
      headphones:set({
        icon = { color = colors.grey },
        label = { drawing = false },
      })
      device_name:set({ label = "No headphones connected" })
    end
  end)
end

-- Output device usually switches when headphones (dis)connect, so
-- volume_change gives a near-instant refresh on top of the 10s poll.
headphones:subscribe({ "routine", "forced", "system_woke", "volume_change" }, update)

headphones:subscribe("mouse.clicked", function(env)
  if env.BUTTON == "right" then
    sbar.exec("open 'x-apple.systempreferences:com.apple.BluetoothSettings'")
    return
  end
  headphones:set({ popup = { drawing = "toggle" } })
end)

headphones:subscribe("mouse.exited.global", function()
  headphones:set({ popup = { drawing = false } })
end)
