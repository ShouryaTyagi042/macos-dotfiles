local colors = require("colors")

-- Neon glow around a group of items.
--
-- SketchyBar shadows are hard offset copies (no blur), so the glow is faked
-- with concentric brackets: a bright 1px ring hugging the pill, then wider,
-- fainter rings. A bracket is always exactly as wide as its members, so each
-- outer ring also spans one more pair of thin spacer items on either side of
-- the group. Brackets draw behind their members, so text stays crisp.
--
--   local g = glow.open("right")
--   local cpu = sbar.add(...)        -- build the group as usual
--   glow.close(g, { cpu.name }, colors.glow.cpu)
--
-- (glow.wrap(position, color, build_fn) does the same with a closure.)
--
-- Returns { rings = {bracket...}, spacers = {item...}, items = {every spacer
-- and ring name} } so a caller can recolour the rings (spaces do, on focus),
-- hide the whole group, or move it (media does, via the spacers).

local glow = {}

local SPACER = 2 -- px each ring grows horizontally per step

local LAYERS = {
  normal = {
    { height = 30, width = 1, alpha = 0.90, radius = 10 },
    { height = 34, width = 2, alpha = 0.30, radius = 12 },
    { height = 38, width = 2, alpha = 0.10, radius = 14 },
  },
  soft = {
    { height = 30, width = 1, alpha = 0.55, radius = 10 },
    { height = 34, width = 2, alpha = 0.14, radius = 12 },
  },
}
glow.LAYERS = LAYERS

local function spacer(position, extra)
  local props = {
    position = position,
    width = SPACER,
    padding_left = 0,
    padding_right = 0,
    icon = { drawing = false },
    label = { drawing = false },
    background = { drawing = false },
  }
  for k, v in pairs(extra or {}) do props[k] = v end
  return sbar.add("item", props)
end

-- open() adds the leading spacers; build the group's items; close() adds the
-- trailing spacers and the rings. Items are laid out in the order they are
-- added, so the spacers end up on either side of the group.
function glow.open(position, opts)
  opts = opts or {}
  local layers = LAYERS[opts.strength or "normal"]
  local g = { position = position, opts = opts, layers = layers, before = {} }
  for i = #layers, 2, -1 do g.before[i] = spacer(position, opts.item_props) end
  return g
end

function glow.close(g, members, color)
  local after = {}
  for i = 2, #g.layers do after[i] = spacer(g.position, g.opts.item_props) end

  local result = { rings = {}, items = {}, spacers = {}, strength = g.opts.strength }
  for _, s in pairs(g.before) do table.insert(result.spacers, s) end
  for _, s in pairs(after) do table.insert(result.spacers, s) end
  for _, s in ipairs(result.spacers) do table.insert(result.items, s.name) end

  for i, layer in ipairs(g.layers) do
    local span = {}
    for _, m in ipairs(members) do table.insert(span, m) end
    for j = 2, i do
      table.insert(span, g.before[j].name)
      table.insert(span, after[j].name)
    end

    local props = {
      background = {
        color = colors.transparent,
        border_color = colors.with_alpha(color, layer.alpha),
        border_width = layer.width,
        height = layer.height,
        corner_radius = layer.radius,
      },
    }
    if g.opts.item_props and g.opts.item_props.drawing ~= nil then
      props.drawing = g.opts.item_props.drawing
    end
    local ring = sbar.add("bracket", span, props)
    result.rings[i] = ring
    table.insert(result.items, ring.name)
  end

  return result
end

function glow.wrap(position, color, build, opts)
  local g = glow.open(position, opts)
  return glow.close(g, build(), color)
end

-- Recolour an existing set of rings (keeps each layer's alpha).
function glow.paint(result, color)
  local layers = LAYERS[result.strength or "normal"]
  for i, ring in ipairs(result.rings) do
    local layer = layers[i] or layers[#layers]
    ring:set({ background = { border_color = colors.with_alpha(color, layer.alpha) } })
  end
end

return glow
