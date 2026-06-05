#!/usr/bin/env python3
"""Render the static LaunchScreen.storyboard marks as baked PNGs so the
storyboard is a pixel-faithful copy of the live SwiftUI LaunchView, giving a
seamless storyboard -> overlay handoff (no flicker / shift).

Two imagesets are produced, mirroring the LaunchView composition
(ring centered on screen; wordmark + tagline group 96 pt above the screen
bottom):

  LaunchRingMark.imageset  -> ring-light.png / ring-dark.png   (130 pt box)
  LaunchWordmark.imageset  -> word-light.png / word-dark.png   (tight text)

Geometry mirrors Caloriest/Domain/LaunchRingGeometry.swift and the type
mirrors Caloriest/DesignSystem/Typography.swift. Token colors mirror
Caloriest/Assets.xcassets/Colors/launch.* + onb.text.

Run: python3 scripts/gen-launch-block.py
It prints the natural point size of each text image for the storyboard
width/height constraints.
"""

import math
import os
from PIL import Image, ImageDraw, ImageFont

ASSETS = "Caloriest/Assets.xcassets"
RING_DIR = f"{ASSETS}/LaunchRingMark.imageset"
WORD_DIR = f"{ASSETS}/LaunchWordmark.imageset"

PT = 3                      # 3x asset
SS = 4                      # supersample factor
S = PT * SS                 # big-buffer px per point

NOMINAL = 1024.0
RING_PT = 130.0
SWEEP = 0.64
NUDGE_DEG = 2.0
DOT_FACTOR = 0.18

WORDMARK = "Caloriest"
TAGLINE = "Track your day"
WORDMARK_PT = 42
TAGLINE_PT = 17
WORDMARK_TRACK = -0.9
TAGLINE_TRACK = 0.2
GAP_TITLE_SUB = 10

THEMES = {
    "light": {
        "arc": (0xB0, 0x8A, 0x5A, 255),
        "track": (0x1F, 0x1F, 0x1F, 26),
        "dot": (0x1F, 0x1F, 0x1F, 255),
        "title": (0x1F, 0x1F, 0x1F, 255),
        "sub": (0x1F, 0x1F, 0x1F, 107),
    },
    "dark": {
        "arc": (0xD9, 0xB8, 0x8A, 255),
        "track": (0xFF, 0xFF, 0xFF, 26),
        "dot": (0xFB, 0xFA, 0xFD, 255),
        "title": (0xF5, 0xF4, 0xF7, 255),
        "sub": (0xF5, 0xF4, 0xF7, 128),
    },
}


def nom(v):
    return v / NOMINAL * RING_PT * S


def load_font(path, size_pt):
    return ImageFont.truetype(path, int(round(size_pt * S)))


def variation(font, name):
    try:
        font.set_variation_by_name(name)
    except Exception:
        pass
    return font


WM_FONT = variation(load_font("/System/Library/Fonts/SFNSRounded.ttf", WORDMARK_PT), "Bold")
TG_FONT = variation(load_font("/System/Library/Fonts/SFNS.ttf", TAGLINE_PT), "Medium")


def text_metrics(font, text, track_pt):
    track = track_pt * S
    width = 0
    asc, desc = 0, 0
    for ch in text:
        b = font.getbbox(ch)
        adv = font.getlength(ch)
        width += adv + track
        asc = max(asc, -b[1])
        desc = max(desc, b[3])
    width -= track
    return width, asc, desc


def draw_tracked(draw, font, text, track_pt, baseline_y, center_x, color):
    track = track_pt * S
    total, _, _ = text_metrics(font, text, track_pt)
    x = center_x - total / 2.0
    for ch in text:
        b = font.getbbox(ch)
        draw.text((x, baseline_y - (-b[1]) - b[1]), ch, font=font, fill=color)
        x += font.getlength(ch) + track


def draw_ring(theme):
    R = nom(340)
    STROKE = nom(120)
    DOTR = nom(120 * DOT_FACTOR)
    pad = int(STROKE)
    box = int(2 * R + STROKE) + 2 * pad
    cx = cy = box / 2.0

    track_img = Image.new("RGBA", (box, box), (0, 0, 0, 0))
    td = ImageDraw.Draw(track_img)
    td.ellipse([cx - R - STROKE / 2, cy - R - STROKE / 2, cx + R + STROKE / 2, cy + R + STROKE / 2],
               fill=theme["track"])
    td.ellipse([cx - R + STROKE / 2, cy - R + STROKE / 2, cx + R - STROKE / 2, cy + R - STROKE / 2],
               fill=(0, 0, 0, 0))

    arc_img = Image.new("RGBA", (box, box), (0, 0, 0, 0))
    d = ImageDraw.Draw(arc_img)
    start = -90.0 + NUDGE_DEG
    end = start + SWEEP * 360.0
    n = max(96, int(SWEEP * 1080))
    outer, inner = [], []
    for i in range(n + 1):
        a = math.radians(start + (end - start) * i / n)
        outer.append((cx + (R + STROKE / 2) * math.cos(a), cy + (R + STROKE / 2) * math.sin(a)))
        inner.append((cx + (R - STROKE / 2) * math.cos(a), cy + (R - STROKE / 2) * math.sin(a)))
    d.polygon(outer + inner[::-1], fill=theme["arc"])
    for ang in (start, end):
        a = math.radians(ang)
        ex, ey = cx + R * math.cos(a), cy + R * math.sin(a)
        d.ellipse([ex - STROKE / 2, ey - STROKE / 2, ex + STROKE / 2, ey + STROKE / 2], fill=theme["arc"])

    a = math.radians(end)
    dx, dy = cx + R * math.cos(a), cy + R * math.sin(a)
    d.ellipse([dx - DOTR, dy - DOTR, dx + DOTR, dy + DOTR], fill=theme["dot"])

    composed = Image.alpha_composite(track_img, arc_img)

    final_px = int(round(RING_PT * S))
    canvas = Image.new("RGBA", (final_px, final_px), (0, 0, 0, 0))
    center = final_px / 2.0
    canvas.alpha_composite(composed, (int(round(center - box / 2.0)), int(round(center - box / 2.0))))
    return canvas.resize((int(RING_PT * PT), int(RING_PT * PT)), Image.LANCZOS)


def draw_words(theme):
    wm_w, wm_asc, wm_desc = text_metrics(WM_FONT, WORDMARK, WORDMARK_TRACK)
    tg_w, tg_asc, tg_desc = text_metrics(TG_FONT, TAGLINE, TAGLINE_TRACK)
    wm_h = wm_asc + wm_desc
    tg_h = tg_asc + tg_desc
    gap = GAP_TITLE_SUB * S

    pad_x = 4 * S
    total_w = max(wm_w, tg_w) + 2 * pad_x
    total_h = wm_h + gap + tg_h

    img = Image.new("RGBA", (int(math.ceil(total_w)), int(math.ceil(total_h))), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    cx = total_w / 2.0

    wm_baseline = wm_asc
    draw_tracked(draw, WM_FONT, WORDMARK, WORDMARK_TRACK, wm_baseline, cx, theme["title"])
    tg_baseline = wm_h + gap + tg_asc
    draw_tracked(draw, TG_FONT, TAGLINE, TAGLINE_TRACK, tg_baseline, cx, theme["sub"])

    out = img.resize((int(round(total_w / SS)), int(round(total_h / SS))), Image.LANCZOS)
    return out, out.width / PT, out.height / PT


def contents_json(light, dark):
    return (
        '{\n  "images" : [\n'
        f'    {{\n      "filename" : "{light}",\n      "idiom" : "universal",\n      "scale" : "3x"\n    }},\n'
        '    {\n      "appearances" : [\n        {\n          "appearance" : "luminosity",\n'
        '          "value" : "dark"\n        }\n      ],\n'
        f'      "filename" : "{dark}",\n      "idiom" : "universal",\n      "scale" : "3x"\n    }}\n'
        '  ],\n  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n'
    )


os.makedirs(RING_DIR, exist_ok=True)
os.makedirs(WORD_DIR, exist_ok=True)

for name, theme in THEMES.items():
    draw_ring(theme).save(f"{RING_DIR}/ring-{name}.png")
    words, w_pt, h_pt = draw_words(theme)
    words.save(f"{WORD_DIR}/word-{name}.png")
    if name == "light":
        print(f"word image natural size: {w_pt:.2f} x {h_pt:.2f} pt")

with open(f"{RING_DIR}/Contents.json", "w") as f:
    f.write(contents_json("ring-light.png", "ring-dark.png"))
with open(f"{WORD_DIR}/Contents.json", "w") as f:
    f.write(contents_json("word-light.png", "word-dark.png"))

print(f"wrote {RING_DIR}/ring-light.png + ring-dark.png  ({int(RING_PT*PT)}px = {RING_PT:.0f}pt @3x)")
print(f"wrote {WORD_DIR}/word-light.png + word-dark.png")
