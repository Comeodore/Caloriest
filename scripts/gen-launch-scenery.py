#!/usr/bin/env python3
"""Bake the launch ambient scenery (scenery-light.png / scenery-dark.png).

LaunchView and the static LaunchScreen.storyboard both render this single
image (scaledToFill / scaleAspectFill), so the storyboard -> SwiftUI overlay
handoff is pixel-identical (no background jump).

Base color is onb.bg; the elliptical-radial blobs (center fraction, radii,
inner color+alpha, transparent stop) mirror Caloriest/DesignSystem/
OnbBackground.swift EXACTLY, so the launch background matches the app's
onboarding/Welcome background (owner decision: unify launch with the app
rather than the launch-handoff tokens). Radii = OnbBackground frame / 2.

Baked at low resolution on purpose: a smooth radial gradient is visually
lossless when downsampled and re-expanded by scaleAspectFill, and a small PNG
is what Apple's launch-screen renderer can actually paint on a cold launch
(see commit f73d3eb). Run: python3 scripts/gen-launch-scenery.py
"""

import math
import os
from PIL import Image

OUT = "Caloriest/Assets.xcassets/LaunchScenery.imageset"

PHONE_W, PHONE_H = 393.0, 852.0   # logical reference phone (storyboard device)
BAKE_W, BAKE_H = 390, 845         # low-res bake (cold-launch safe)
SS = 3                            # supersample then downscale

# base + blobs mirror OnbBackground.swift; radii = OnbBackground frame / 2.
# blob tuple: (centerXfrac, centerYfrac, radiusX, radiusY, color, alpha, stop)
# listed bottom-to-top (last drawn on top), matching OnbBackground's reversed draw.
THEMES = {
    "light": {
        "base": (0xF5, 0xF4, 0xF7),
        "blobs": [
            (0.50, 0.50, 560, 460, (143, 145, 124), 0.18, 0.65),
            (0.88, 0.80, 560, 460, (235, 219, 211), 0.55, 0.60),
            (0.12, 0.16, 720, 480, (185, 199, 224), 0.45, 0.60),
        ],
    },
    "dark": {
        "base": (0x18, 0x18, 0x19),
        "blobs": [
            (0.88, 0.80, 560, 460, (130, 110, 95), 0.30, 0.60),
            (0.12, 0.16, 720, 480, (80, 100, 130), 0.35, 0.60),
        ],
    },
}


def render(theme):
    W, H = int(PHONE_W * SS), int(PHONE_H * SS)
    base = theme["base"]
    img = Image.new("RGB", (W, H), base)
    px = img.load()
    blobs = []
    for cxf, cyf, rx, ry, color, a0, stop in theme["blobs"]:
        blobs.append((cxf * W, cyf * H, rx * SS, ry * SS, color, a0, stop))
    for y in range(H):
        for x in range(W):
            r, g, b = px[x, y]
            for cx, cy, rx, ry, color, a0, stop in blobs:
                e = math.sqrt(((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2)
                if e >= stop:
                    continue
                a = a0 * (1.0 - e / stop)
                r = r + (color[0] - r) * a
                g = g + (color[1] - g) * a
                b = b + (color[2] - b) * a
            px[x, y] = (int(round(r)), int(round(g)), int(round(b)))
    return img.resize((BAKE_W, BAKE_H), Image.LANCZOS)


os.makedirs(OUT, exist_ok=True)
for name, theme in THEMES.items():
    render(theme).save(f"{OUT}/scenery-{name}.png")
    print(f"wrote {OUT}/scenery-{name}.png ({BAKE_W}x{BAKE_H})")
