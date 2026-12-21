"""Render images/backdrop.png: the Dracula "night glow" gradient behind the bar.

Needs Pillow (`pip install pillow`). Re-run after changing colours or bar
height:  python3 helpers/gen_backdrop.py

SketchyBar draws a background image starting at its item, so the backdrop
item sits at the far left and the image runs rightwards from there. The colour
sweep spans SWEEP_PT (your 2560pt display); the image continues in purple up
to 3840pt so a wider screen is still covered. Rendered at 2x for retina;
items/backdrop.lua draws it at scale 0.5.
"""
import os
from PIL import Image

W_PT, H_PT, SCALE = 3840, 40, 2
SWEEP_PT = 2560
W, H = W_PT * SCALE, H_PT * SCALE

PURPLE = (189, 147, 249)
PINK = (255, 121, 198)
CYAN = (139, 233, 253)

# Hue sweep across the bar: purple -> pink -> purple -> cyan -> purple
STOPS = [(0.00, PURPLE), (0.30, PINK), (0.50, PURPLE), (0.72, CYAN), (1.00, PURPLE)]


def hue(t):
    for (t0, c0), (t1, c1) in zip(STOPS, STOPS[1:]):
        if t <= t1:
            f = (t - t0) / (t1 - t0)
            return tuple(round(a + (b - a) * f) for a, b in zip(c0, c1))
    return STOPS[-1][1]


def main():
    img = Image.new("RGBA", (W, H))
    px = img.load()
    line = 2 * SCALE // 2        # 1pt neon line along the bottom edge
    halo = 10 * SCALE            # glow rising off that line
    for x in range(W):
        r, g, b = hue(min(1.0, x / (SWEEP_PT * SCALE - 1)))
        for y in range(H):
            from_bottom = H - 1 - y
            # Faint haze that thickens towards the bottom of the bar
            a = 0.22 * (y / (H - 1)) ** 2
            if from_bottom < line:
                a = 0.80
            elif from_bottom < line + halo:
                a = max(a, 0.30 * (1 - (from_bottom - line) / halo) ** 2)
            px[x, y] = (r, g, b, round(a * 255))
    out = os.path.join(os.path.dirname(__file__), "..", "images", "backdrop.png")
    img.save(os.path.normpath(out), optimize=True)


if __name__ == "__main__":
    main()
