local icons = require("icons")
local colors = require("colors")
local glow = require("helpers.glow")
local settings = require("settings")

-- Shows whether Bluetooth headphones (anything connected that speaks A2DP, or
-- that macOS classes as headphones/headset) are connected, plus their battery.
-- system_profiler -json is parsed into a Lua table by sbar.exec.

local popup_width = 220

local glow_group = glow.open("right")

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
    width = 0,
    max_chars = 16,
    padding_right = 0,
  },
  update_freq = 10,
  popup = { align = "center" },
  background = { color = colors.transparent, border_width = 0, height = 24 },
})

sbar.add("bracket", "widgets.headphones.bracket", { headphones.name }, {
  background = { color = colors.bg1 },
})

glow.close(glow_group, { headphones.name }, colors.glow.headphones)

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

-- nil until the first poll, so the initial paint is not animated
local was_connected = nil

local function update()
  sbar.exec("system_profiler SPBluetoothDataType -json 2>/dev/null", function(data)
    local device = find_connected(data)
    local connected = device ~= nil
    local changed = was_connected ~= nil and connected ~= was_connected
    was_connected = connected

    device_name:set({
      label = connected
        and (device.name .. (device.battery and ("  " .. device.battery) or ""))
        or "No headphones connected",
    })
    if connected then headphones:set({ label = { string = device.name } }) end

    local function paint()
      headphones:set({
        icon = { color = connected and colors.blue or colors.grey },
        label = {
          width = connected and "dynamic" or 0,
          padding_right = connected and settings.paddings or 0,
        },
      })
    end

    if not changed then
      paint()
      return
    end

    -- Name slides open (or shut) while the icon hops up and settles back
    sbar.animate("tanh", 25, paint)
    sbar.animate("sin", 8, function()
      headphones:set({ icon = { y_offset = connected and 6 or -4 } })
      headphones:set({ icon = { y_offset = 0 } })
    end)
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

headphones:subscribe("mouse.entered", function()
  sbar.animate("tanh", 12, function()
    headphones:set({ background = { color = colors.bg2 } })
  end)
end)

headphones:subscribe("mouse.exited", function()
  sbar.animate("tanh", 12, function()
    headphones:set({ background = { color = colors.transparent } })
  end)
end)

headphones:subscribe("mouse.exited.global", function()
  headphones:set({ popup = { drawing = false } })
end)
