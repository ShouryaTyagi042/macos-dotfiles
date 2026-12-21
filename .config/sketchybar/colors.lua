-- Dracula, "night glow" variant: the standard Dracula accents over a darker
-- base (#191a21 / #21222c instead of #282a36), so the neon glow reads.
-- `blue` is Dracula purple: it is the main accent everywhere (focused
-- workspace, graphs, icons). ~/.config/borders/bordersrc uses the same purple
-- for the focused-window outline, so the bar and the window borders agree. If
-- you retune one, retune the other.
return {
  black = 0xff191a21,
  white = 0xfff8f8f2,
  red = 0xffff5555,
  green = 0xff50fa7b,
  blue = 0xffbd93f9,    -- Dracula purple
  purple = 0xffbd93f9,
  cyan = 0xff8be9fd,
  yellow = 0xfff1fa8c,
  orange = 0xffffb86c,
  magenta = 0xffff79c6, -- Dracula pink
  pink = 0xffff79c6,
  grey = 0xff6272a4,    -- Dracula comment
  transparent = 0x00000000,

  -- Spotify brand green, used only for the media item's playing state
  spotify = 0xff1db954,

  bar = {
    bg = 0xf0111218,
    border = 0xff191a21,
  },
  popup = {
    bg = 0xe0191a21,
    border = 0xffbd93f9,
  },
  bg1 = 0xff21222c,
  bg2 = 0xff2c2e3e,

  -- Per-group glow accents, read left to right across the right-hand widgets
  -- so the bar sweeps purple -> pink -> cyan -> green like a gradient.
  glow = {
    apple = 0xffbd93f9,
    space = 0xffff79c6,
    front_app = 0xffbd93f9,
    cpu = 0xffbd93f9,
    wifi = 0xffd48bec,
    headphones = 0xffff79c6,
    volume = 0xff8be9fd,
    battery = 0xff50fa7b,
    calendar = 0xffbd93f9,
  },

  with_alpha = function(color, alpha)
    if alpha > 1.0 or alpha < 0.0 then return color end
    return (color & 0x00ffffff) | (math.floor(alpha * 255.0) << 24)
  end,
}
