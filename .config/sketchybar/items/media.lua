local icons = require("icons")
local colors = require("colors")
local settings = require("settings")
local glow = require("helpers.glow")

-- Spotify: a compact cover in the bar, expanding to a mini-player popup.
--
-- State and control both go through helpers/spotify.sh, which drives Spotify's
-- AppleScript dictionary. The upstream `media_change` event and nowplaying-cli
-- read Apple's private MediaRemote framework, restricted to first-party apps in
-- macOS 15.4 — on 26.x it returns null even with a track loaded, so the item
-- never drew at all.
--
-- Layout note: sketchybar popups are a single row *or* a single column
-- (popup.horizontal is one flag for the whole popup), so this is one wide row
-- rather than the 2D panel a native widget would use. The three text lines are
-- stacked by giving their items zero width and offsetting the labels
-- vertically, then reserving the space with a spacer.

-- Placement: centred on an external monitor, where the middle of the bar is
-- empty, and kept on the right whenever the built-in (notched) display is
-- active, since the notch eats the centre there. In the centre the item grows
-- into a "now playing" capsule: title/artist always shown and a live
-- equaliser, inside a Spotify-green glow. Transport controls live in the
-- drop-down card, opened by clicking anywhere on the item.

local HELPER = "$CONFIG_DIR/helpers/spotify.sh"

-- Poll slowly for the bar item; the frequency is raised while the popup is open
-- so the play/pause and shuffle/repeat glyphs keep up with changes made from
-- Spotify itself, and dropped again on close.
local POLL_IDLE = 2
local POLL_OPEN = 1

local ART_DIR = "/tmp/sketchybar-spotify-art"
-- SketchyBar's image `scale` multiplies the *source* pixels, so the art is
-- resized on disk to a known size and always rendered at ART_SCALE. Sizes are
-- 2x the displayed height for retina. Cover art from Spotify is 640x640; left
-- unscaled it renders ~544px tall and paints over the whole bar.
local ART_SCALE = 0.5
local ART_BAR_PX = 44  -- 22pt in the bar
local ART_POP_PX = 80  -- 40pt in the popup

-- ─── bar item ──────────────────────────────────────────────────────────────

local glow_group = glow.open("right", {
  strength = "soft",
  item_props = { drawing = false },
})

-- Spotify logo at the outer edge of the group (sketchybar-app-font glyph, the
-- same font the workspace icons use)
local media_logo = sbar.add("item", "media.logo", {
  position = "right",
  drawing = false,
  padding_left = 6,
  padding_right = 2,
  icon = { drawing = false },
  label = {
    string = ":spotify:",
    font = "sketchybar-app-font:Regular:16.0",
    color = colors.spotify,
    y_offset = -1,
  },
})

local media_cover = sbar.add("item", "media.cover", {
  position = "right",
  background = {
    image = {
      scale = ART_SCALE,
      corner_radius = 9,
      border_width = 1,
      border_color = colors.with_alpha(colors.spotify, 0.6),
    },
    color = colors.transparent,
    border_width = 0,
  },
  label = { drawing = false },
  icon = { drawing = false },
  drawing = false,
  update_freq = POLL_IDLE,
  updates = true,
  popup = {
    align = "center",
    horizontal = true,
    -- Card, not a strip: a rounder corner than the 9 the other popups use.
    -- The height is left alone -- sketchybar derives it from the tallest item
    -- (the 40pt cover art), and an explicit popup.background.height is ignored.
    background = {
      corner_radius = 14,
      border_width = 2,
      border_color = colors.popup.border,
      color = colors.popup.bg,
    },
  }
})

local media_artist = sbar.add("item", "media.artist", {
  position = "right",
  drawing = false,
  padding_left = 3,
  padding_right = 0,
  width = 0,
  icon = { drawing = false },
  label = {
    width = 0,
    font = { size = 9 },
    color = colors.with_alpha(colors.white, 0.6),
    max_chars = 18,
    y_offset = 6,
  },
})

local media_title = sbar.add("item", "media.title", {
  position = "right",
  drawing = false,
  padding_left = 3,
  padding_right = 0,
  icon = { drawing = false },
  label = {
    font = { size = 11 },
    color = colors.white,
    width = 0,
    max_chars = 16,
    y_offset = -5,
  },
})

-- ─── centre-only extras ───────────────────────────────────────────────────

-- Fake spectrum: random levels pushed into a graph while playing. Spotify
-- exposes no audio data over AppleScript, so it is decorative, not real.
local media_eq = sbar.add("graph", "media.eq", 26, {
  position = "right",
  drawing = false,
  padding_left = 8,
  padding_right = 4,
  width = 26,
  graph = {
    color = colors.spotify,
    fill_color = colors.with_alpha(colors.spotify, 0.35),
    line_width = 1.0,
  },
  background = { height = 18, color = colors.transparent, border_width = 0, drawing = true },
  icon = { drawing = false },
  label = { drawing = false },
})

-- Everything that sits in the bar, in layout order, plus the glow.
local BAR_ITEMS = { media_logo, media_cover, media_artist, media_title }
local EXTRAS = { media_eq }
local media_glow = glow.close(glow_group, {
  media_logo.name, media_cover.name, media_artist.name, media_title.name, media_eq.name,
}, colors.spotify)

-- ─── popup: cover ──────────────────────────────────────────────────────────

local POPUP = "popup." .. media_cover.name

local pop_art = sbar.add("item", "media.pop.art", {
  position = POPUP,
  width = ART_POP_PX * ART_SCALE + 8,
  background = {
    image = {
      scale = ART_SCALE,
      corner_radius = 6,
      border_width = 0,
    },
    color = colors.transparent,
    border_width = 0,
    height = ART_POP_PX * ART_SCALE,
  },
  icon = { drawing = false },
  label = { drawing = false },
})

-- ─── popup: stacked title / album / artist ─────────────────────────────────
-- Zero-width items draw at the same x and overflow, so the vertical offsets
-- stack them into three lines. media_title/media_artist above use the same
-- trick in the bar itself.

local function text_line(name, y_offset, color, style, size)
  return sbar.add("item", name, {
    position = POPUP,
    width = 0,
    icon = { drawing = false },
    label = {
      string = "",
      -- Deliberately no `width = 0` here. The *item* is zero-width so the three
      -- lines overlay at the same x; the label must stay dynamic or it renders
      -- at zero width and never appears.
      y_offset = y_offset,
      color = color,
      max_chars = 20,
      align = "left",
      font = {
        family = settings.font.text,
        style = settings.font.style_map[style],
        size = size,
      },
    },
  })
end

local pop_title = text_line("media.pop.title", 13, colors.white, "Bold", 13.0)
local pop_album = text_line("media.pop.album", 0, colors.spotify, "Semibold", 11.0)
local pop_artist = text_line("media.pop.artist", -13, colors.grey, "Semibold", 11.0)

-- Reserves the horizontal space the three zero-width lines overflow into.
-- Sized to the 20-char cap above: any wider and the card carries dead space
-- between the text and the transport buttons.
sbar.add("item", "media.pop.textpad", {
  position = POPUP,
  width = 160,
  icon = { drawing = false },
  label = { drawing = false },
})

-- ─── popup: transport ──────────────────────────────────────────────────────

local function button(name, glyph, action, color)
  return sbar.add("item", name, {
    position = POPUP,
    icon = {
      string = glyph,
      color = color or colors.white,
      font = { family = settings.font.text, size = 14.0 },
      padding_left = 6,
      padding_right = 6,
    },
    label = { drawing = false },
    click_script = HELPER .. " " .. action,
  })
end

local pop_shuffle = button("media.pop.shuffle", icons.media.shuffle, "shuffle", colors.grey)
button("media.pop.prev", icons.media.back, "prev")
local pop_play = button("media.pop.play", icons.media.play_pause, "playpause", colors.spotify)
button("media.pop.next", icons.media.forward, "next")
local pop_loop = button("media.pop.loop", icons.media.loop, "loop", colors.grey)

-- The scrubber (elapsed / seek slider / remaining) and the volume slider used
-- to sit here. They are the only reason the popup needed the finer POLL_OPEN
-- tick, and they stretched it into a full-width strip; the card keeps just the
-- five transport controls. helpers/spotify.sh still implements `seek` and
-- `volume`, so re-adding them is a matter of restoring the items.

-- ─── hover behaviour in the bar ────────────────────────────────────────────

local interrupt = 0
local centered = false
local function animate_detail(detail)
  if centered then detail = true end
  if (not detail) then interrupt = interrupt - 1 end
  if interrupt > 0 and (not detail) then return end

  sbar.animate("tanh", 30, function()
    media_artist:set({ label = { width = detail and "dynamic" or 0 } })
    media_title:set({ label = { width = detail and "dynamic" or 0 } })
  end)
end

-- ─── artwork ───────────────────────────────────────────────────────────────

local current_track = nil
local current_art = nil

local function set_artwork(track_id, url)
  if not url or url == "" or track_id == current_art then return end
  current_art = track_id

  -- Cached per track id and per size: sketchybar caches images by path, so a
  -- fixed filename would keep showing the first cover it ever loaded.
  local slug = ART_DIR .. "/" .. string.gsub(track_id, "[^%w]", "_")
  local bar_path = slug .. "-" .. ART_BAR_PX .. ".jpg"
  local pop_path = slug .. "-" .. ART_POP_PX .. ".jpg"

  local fetch = "mkdir -p " .. ART_DIR .. " && { [ -f " .. pop_path .. " ] || { "
    .. "curl -sfL -m 5 -o " .. slug .. "-src.jpg '" .. url .. "' && "
    .. "cp " .. slug .. "-src.jpg " .. bar_path .. " && sips -Z " .. ART_BAR_PX .. " " .. bar_path .. " >/dev/null 2>&1 && "
    .. "cp " .. slug .. "-src.jpg " .. pop_path .. " && sips -Z " .. ART_POP_PX .. " " .. pop_path .. " >/dev/null 2>&1; "
    .. "rm -f " .. slug .. "-src.jpg; }; }"

  sbar.exec(fetch, function()
    media_cover:set({ background = { image = { string = bar_path, scale = ART_SCALE } } })
    pop_art:set({ background = { image = { string = pop_path, scale = ART_SCALE } } })
  end)
end

-- ─── poll ──────────────────────────────────────────────────────────────────

local is_playing = false

local function hide()
  is_playing = false
  if current_track == nil then return end
  current_track = nil
  current_art = nil
  media_cover:set({ drawing = false, popup = { drawing = false } })
  media_logo:set({ drawing = false })
  media_artist:set({ drawing = false })
  media_title:set({ drawing = false })
  for _, item in ipairs(EXTRAS) do item:set({ drawing = false }) end
  for _, name in ipairs(media_glow.items) do sbar.set(name, { drawing = false }) end
end

local function render(f)
  local playing = (f.state == "playing")

  media_cover:set({
    drawing = true,
    background = {
      image = {
        border_color = playing and colors.with_alpha(colors.spotify, 0.6)
          or colors.with_alpha(colors.grey, 0.5),
      },
    },
  })
  media_logo:set({ drawing = true })
  media_artist:set({ drawing = true, label = { string = f.artist or "" } })
  media_title:set({ drawing = true, label = { string = f.title or "" } })
  for _, item in ipairs(EXTRAS) do item:set({ drawing = centered }) end
  for _, name in ipairs(media_glow.items) do sbar.set(name, { drawing = true }) end
  is_playing = playing

  pop_title:set({ label = { string = f.title or "" } })
  pop_album:set({ label = { string = f.album or "" } })
  pop_artist:set({ label = { string = f.artist or "" } })

  pop_play:set({ icon = { string = playing and icons.media.pause or icons.media.play } })
  pop_shuffle:set({ icon = { color = f.shuffling == "true" and colors.spotify or colors.grey } })
  pop_loop:set({ icon = { color = f.repeating == "true" and colors.spotify or colors.grey } })

  if f.track_id then set_artwork(f.track_id, f.art_url) end

  -- Only slide the bar detail out on an actual track change; otherwise every
  -- poll would retrigger the animation.
  if f.track_id ~= current_track then
    current_track = f.track_id
    if playing then
      animate_detail(true)
      interrupt = interrupt + 1
      sbar.delay(5, animate_detail)
    end
  end
end

local function poll()
  sbar.exec(HELPER .. " get", function(result)
    local lines = {}
    for line in string.gmatch(result or "", "[^\r\n]+") do
      lines[#lines + 1] = line
    end

    -- Field order is fixed by helpers/spotify.sh
    local f = {
      state = lines[1], title = lines[2], album = lines[3], artist = lines[4],
      track_id = lines[5], art_url = lines[6], position = lines[7],
      duration = lines[8], shuffling = lines[9], repeating = lines[10],
      volume = lines[11],
    }

    if f.state ~= "playing" and f.state ~= "paused" then
      hide()
      return
    end

    render(f)
  end)
end

-- ─── placement ─────────────────────────────────────────────────────────────

local function apply_layout(center)
  centered = center
  local position = center and "center" or "right"
  for _, item in ipairs(BAR_ITEMS) do item:set({ position = position }) end
  for _, item in ipairs(EXTRAS) do item:set({ position = position }) end
  for _, spacer in ipairs(media_glow.spacers) do spacer:set({ position = position }) end
  -- Centre: text always out. Right: collapsed until hover/track change.
  media_artist:set({ label = { width = center and "dynamic" or 0 } })
  media_title:set({ label = { width = center and "dynamic" or 0 } })
  current_track = nil -- force a full re-render on the next poll
  poll()
end

-- The built-in panel only shows up in system_profiler while it is active
-- (lid open); in clamshell mode only the external monitor is listed.
local function update_layout()
  sbar.exec("system_profiler SPDisplaysDataType | grep -cE 'Built-in|Connection Type: Internal'", function(out)
    local builtin_active = (tonumber(out) or 0) > 0
    if (not builtin_active) ~= centered then apply_layout(not builtin_active) end
  end)
end

-- Equaliser: ~8 random pushes a second while playing in the centre, idle
-- otherwise (a slow check so it restarts when playback resumes).
local function eq_tick()
  if centered and is_playing then
    media_eq:push({ 0.15 + math.random() * 0.85 })
    sbar.delay(0.12, eq_tick)
  else
    sbar.delay(1, eq_tick)
  end
end
eq_tick()

media_cover:subscribe({ "display_change", "system_woke" }, update_layout)
update_layout()

media_cover:subscribe({ "routine", "forced", "system_woke" }, poll)

media_cover:subscribe("mouse.entered", function(env)
  interrupt = interrupt + 1
  animate_detail(true)
end)

media_cover:subscribe("mouse.exited", function(env)
  animate_detail(false)
end)

local function set_popup(open)
  media_cover:set({
    popup = { drawing = open },
    update_freq = open and POLL_OPEN or POLL_IDLE,
  })
  if open then poll() end
end

-- The whole capsule (cover, text, equaliser) opens the controls drop-down
local function toggle_popup()
  set_popup(media_cover:query().popup.drawing == "off")
end
for _, item in ipairs({ media_logo, media_cover, media_artist, media_title, media_eq }) do
  item:subscribe("mouse.clicked", toggle_popup)
end

media_title:subscribe("mouse.exited.global", function(env)
  set_popup(false)
end)
