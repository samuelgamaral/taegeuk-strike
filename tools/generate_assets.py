#!/usr/bin/env python3
"""Generate pixel-art spritesheets, atlas manifest, Android icons, and retro WAV audio
for Taegeuk Strike.

Palette (Taegeuk & Obangsaek + Dan The Man bold ink outlines):
  - Dobok White:    #F7F5EE
  - Taegeuk Red:    #CD2E3A
  - Taegeuk Blue:   #0047A0
  - Ink Black:      #141824
  - Imperial Gold:  #F2B705
  - Dancheong Jade: #1E8A6E
"""

from __future__ import annotations

import json
import math
import os
import random
import struct
import wave
from pathlib import Path
from typing import Dict, Iterable, List, Optional, Sequence, Tuple

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
IMG_DIR = ROOT / "assets" / "images"
AUDIO_DIR = ROOT / "assets" / "audio"
RES_DIR = ROOT / "android" / "app" / "src" / "main" / "res"

RGBA = Tuple[int, int, int, int]


def hx(code: str, a: int = 255) -> RGBA:
    c = code.lstrip("#")
    return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), a)


# Core palette
TRANSP: RGBA = (0, 0, 0, 0)
INK = hx("#141824")
INK_SOFT = hx("#232A3E")
WHITE = hx("#F7F5EE")
WHITE_PURE = hx("#FFFFFF")
WHITE_SH = hx("#D3DBE8")
WHITE_DP = hx("#9AA9BF")

RED = hx("#CD2E3A")
RED_HI = hx("#F25763")
RED_SH = hx("#8E1A25")

BLUE = hx("#0047A0")
BLUE_HI = hx("#2D82E0")
BLUE_SH = hx("#002B66")

GOLD = hx("#F2B705")
GOLD_HI = hx("#FFE47A")
GOLD_SH = hx("#B37D00")

JADE = hx("#1E8A6E")
JADE_HI = hx("#3EC19D")
JADE_SH = hx("#115442")

SKIN = hx("#F5C399")
SKIN_HI = hx("#FFE2C4")
SKIN_SH = hx("#D19168")

HAIR = hx("#1F263D")
HAIR_HI = hx("#3E4C73")

# Pure grayscale belt mask colors (for runtime BlendMode.modulate tinting)
BELT_BASE = (255, 255, 255, 255)
BELT_SH = (212, 212, 212, 255)
BELT_DP = (160, 160, 160, 255)

# Biome / material colors
WOOD_0 = hx("#B6753D")
WOOD_1 = hx("#C98649")
WOOD_2 = hx("#9E6131")
WOOD_3 = hx("#7A451F")

TERRA_0 = hx("#C86D4E")
TERRA_1 = hx("#D98260")
TERRA_2 = hx("#A8543A")
TERRA_3 = hx("#7E3B29")

MOSS_0 = hx("#52705A")
MOSS_1 = hx("#698B6B")
MOSS_2 = hx("#3D5546")
MOSS_3 = hx("#2C3E34")

BAMBOO_HI = hx("#6ED46E")
BAMBOO = hx("#2E9E5B")
BAMBOO_SH = hx("#1A663A")

SLATE_0 = hx("#434C63")
SLATE_1 = hx("#55617D")
SLATE_2 = hx("#32394C")
SLATE_3 = hx("#222736")

CYAN_HI = hx("#94F7FF")
CYAN = hx("#32C5E9")
CYAN_SH = hx("#16739C")

ORANGE = hx("#F77F22")
ORANGE_HI = hx("#FFC04C")
PURPLE_DK = hx("#3B2454")
PURPLE = hx("#6E3FA3")
PURPLE_HI = hx("#A56EE0")


# ---------------------------------------------------------------------------
# Crisp pixel-art drawing helpers (zero anti-aliasing)
# ---------------------------------------------------------------------------

def new_canvas(w: int, h: int) -> Image.Image:
    return Image.new("RGBA", (w, h), TRANSP)


def px(img: Image.Image, x: int, y: int, color: RGBA) -> None:
    if color[3] == 0:
        return
    ix, iy = int(round(x)), int(round(y))
    if 0 <= ix < img.width and 0 <= iy < img.height:
        if color[3] == 255:
            img.putpixel((ix, iy), color)
        else:
            bg = img.getpixel((ix, iy))
            sa = color[3] / 255.0
            ba = bg[3] / 255.0
            oa = sa + ba * (1.0 - sa)
            if oa <= 0:
                return
            r = int((color[0] * sa + bg[0] * ba * (1.0 - sa)) / oa)
            g = int((color[1] * sa + bg[1] * ba * (1.0 - sa)) / oa)
            b = int((color[2] * sa + bg[2] * ba * (1.0 - sa)) / oa)
            img.putpixel((ix, iy), (r, g, b, int(oa * 255)))


def rect(img: Image.Image, x0: int, y0: int, x1: int, y1: int, color: RGBA) -> None:
    for yy in range(int(y0), int(y1) + 1):
        for xx in range(int(x0), int(x1) + 1):
            px(img, xx, yy, color)


def ellipse(img: Image.Image, cx: float, cy: float, rx: float, ry: float, color: RGBA) -> None:
    x0 = max(0, int(math.floor(cx - rx - 1)))
    x1 = min(img.width - 1, int(math.ceil(cx + rx + 1)))
    y0 = max(0, int(math.floor(cy - ry - 1)))
    y1 = min(img.height - 1, int(math.ceil(cy + ry + 1)))
    rx2 = max(rx * rx, 0.25)
    ry2 = max(ry * ry, 0.25)
    for yy in range(y0, y1 + 1):
        dy = yy - cy
        for xx in range(x0, x1 + 1):
            dx = xx - cx
            if (dx * dx) / rx2 + (dy * dy) / ry2 <= 1.0:
                px(img, xx, yy, color)


def line(img: Image.Image, x0: int, y0: int, x1: int, y1: int, color: RGBA, thickness: int = 1) -> None:
    dx = abs(x1 - x0)
    dy = abs(y1 - y0)
    sx = 1 if x0 < x1 else -1
    sy = 1 if y0 < y1 else -1
    err = dx - dy
    x, y = x0, y0
    r = (thickness - 1) / 2.0
    while True:
        if thickness <= 1:
            px(img, x, y, color)
        else:
            ellipse(img, x, y, r, r, color)
        if x == x1 and y == y1:
            break
        e2 = 2 * err
        if e2 > -dy:
            err -= dy
            x += sx
        if e2 < dx:
            err += dx
            y += sy


def poly(img: Image.Image, pts: Sequence[Tuple[int, int]], color: RGBA) -> None:
    if len(pts) < 3:
        return
    overlay = new_canvas(img.width, img.height)
    d = ImageDraw.Draw(overlay)
    d.polygon(list(pts), fill=color)
    img.alpha_composite(overlay)


def arc_band(
    img: Image.Image,
    cx: float,
    cy: float,
    r_inner: float,
    r_outer: float,
    a_start_deg: float,
    a_end_deg: float,
    color: RGBA,
    steps: int = 64,
) -> None:
    for i in range(steps + 1):
        t = i / steps
        ang = math.radians(a_start_deg + (a_end_deg - a_start_deg) * t)
        # Tapering thickness at ends for juicy swoosh
        taper = math.sin(math.pi * t)
        ri = r_inner + (r_outer - r_inner) * 0.35 * (1.0 - taper)
        ro = r_outer - (r_outer - r_inner) * 0.25 * (1.0 - taper)
        rr = ri
        while rr <= ro:
            px(img, round(cx + math.cos(ang) * rr), round(cy + math.sin(ang) * rr), color)
            rr += 0.6


def add_outline(img: Image.Image, outline: RGBA = INK, skip_colors: Optional[set] = None) -> Image.Image:
    out = img.copy()
    w, h = img.size
    src = img.load()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] >= 200:
                continue
            has_neighbor = False
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h:
                    p = src[nx, ny]
                    if p[3] >= 200 and (skip_colors is None or p not in skip_colors):
                        has_neighbor = True
                        break
            if has_neighbor:
                dst[x, y] = outline
    return out


def composite_above(base: Image.Image, top: Image.Image) -> Image.Image:
    out = base.copy()
    out.alpha_composite(top)
    return out


# ---------------------------------------------------------------------------
# Hero spritesheet (32x32, Dan The Man chunky Taekwondo fighter + belt mask)
# ---------------------------------------------------------------------------

def _draw_hero_head(
    img: Image.Image,
    hx0: int,
    hy0: int,
    expr: str = "fierce",
    tail_dx: int = -1,
    tail_dy: int = 0,
    tilt_y: int = 0,
) -> None:
    """Chunky expressive 10x9 head anchored at top-left (hx0, hy0)."""
    # Face base
    rect(img, hx0 + 1, hy0 + 2, hx0 + 9, hy0 + 8, SKIN)
    rect(img, hx0 + 2, hy0 + 8, hx0 + 8, hy0 + 9, SKIN_SH)
    # Cheek/chin highlight
    px(img, hx0 + 8, hy0 + 5, SKIN_HI)
    px(img, hx0 + 7, hy0 + 4, SKIN_HI)
    # Ear
    rect(img, hx0, hy0 + 5, hx0 + 1, hy0 + 6, SKIN_SH)
    # Hair mass + dramatic spikes
    rect(img, hx0, hy0 + 1, hx0 + 9, hy0 + 3, HAIR)
    rect(img, hx0, hy0 + 2, hx0 + 1, hy0 + 5, HAIR)
    # Spikes pointing up-left and forward
    poly(img, [(hx0 - 1, hy0 + 2), (hx0 + 2, hy0 - 2), (hx0 + 3, hy0 + 2)], HAIR)
    poly(img, [(hx0 + 2, hy0 + 1), (hx0 + 5, hy0 - 3), (hx0 + 6, hy0 + 1)], HAIR)
    poly(img, [(hx0 + 5, hy0 + 1), (hx0 + 8, hy0 - 2), (hx0 + 9, hy0 + 2)], HAIR)
    poly(img, [(hx0 + 7, hy0 + 2), (hx0 + 11, hy0), (hx0 + 9, hy0 + 3)], HAIR)
    # Hair highlights
    px(img, hx0 + 2, hy0, HAIR_HI)
    px(img, hx0 + 5, hy0 - 1, HAIR_HI)
    px(img, hx0 + 8, hy0, HAIR_HI)
    px(img, hx0 + 3, hy0 + 1, HAIR_HI)

    # Taegeuk red headband across forehead
    rect(img, hx0, hy0 + 3, hx0 + 9, hy0 + 4, RED)
    rect(img, hx0 + 2, hy0 + 3, hx0 + 7, hy0 + 3, RED_HI)
    # Small Taegeuk blue knot dot at back of head
    rect(img, hx0 - 1, hy0 + 3, hx0, hy0 + 4, BLUE)
    # Flowing twin headband tails (clamped inside frame)
    tx1 = max(2, hx0 - 2)
    ty1 = hy0 + 3 + tail_dy
    end_x1 = max(1, tx1 + tail_dx * 2)
    end_x2 = max(0, tx1 + tail_dx * 3)
    line(img, hx0 - 1, hy0 + 3, end_x1, max(1, ty1 - 1), RED, 1)
    line(img, hx0 - 1, hy0 + 4, end_x2, min(img.height - 2, ty1 + 1), RED_SH, 1)
    px(img, end_x1, max(1, ty1 - 1), RED_HI)
    px(img, end_x2, min(img.height - 2, ty1 + 1), BLUE_HI)

    # Facial expression (facing right)
    if expr == "fierce":
        rect(img, hx0 + 4, hy0 + 5, hx0 + 5, hy0 + 6, WHITE_PURE)
        px(img, hx0 + 5, hy0 + 6, INK)
        rect(img, hx0 + 7, hy0 + 5, hx0 + 8, hy0 + 6, WHITE_PURE)
        px(img, hx0 + 8, hy0 + 6, INK)
        # Brows
        rect(img, hx0 + 4, hy0 + 4, hx0 + 5, hy0 + 4, INK)
        line(img, hx0 + 7, hy0 + 5, hx0 + 9, hy0 + 4, INK)
        # Determined smirk
        px(img, hx0 + 6, hy0 + 7, SKIN_SH)
        px(img, hx0 + 7, hy0 + 7, INK)
    elif expr == "shout":
        rect(img, hx0 + 4, hy0 + 5, hx0 + 5, hy0 + 6, WHITE_PURE)
        px(img, hx0 + 5, hy0 + 5, INK)
        rect(img, hx0 + 7, hy0 + 5, hx0 + 8, hy0 + 6, WHITE_PURE)
        px(img, hx0 + 8, hy0 + 5, INK)
        line(img, hx0 + 3, hy0 + 4, hx0 + 5, hy0 + 5, INK)
        line(img, hx0 + 7, hy0 + 5, hx0 + 9, hy0 + 4, INK)
        # Open shouting mouth!
        rect(img, hx0 + 6, hy0 + 7, hx0 + 8, hy0 + 8, RED_SH)
        px(img, hx0 + 7, hy0 + 7, WHITE_PURE)
    elif expr == "hurt":
        # Wincing eyes (> <)
        px(img, hx0 + 4, hy0 + 5, INK)
        px(img, hx0 + 5, hy0 + 6, INK)
        px(img, hx0 + 8, hy0 + 5, INK)
        px(img, hx0 + 7, hy0 + 6, INK)
        # Open grimace
        rect(img, hx0 + 5, hy0 + 7, hx0 + 8, hy0 + 8, INK)
        rect(img, hx0 + 6, hy0 + 7, hx0 + 7, hy0 + 7, WHITE_PURE)
    elif expr == "fury":
        # Glowing golden-cyan determined eyes!
        rect(img, hx0 + 4, hy0 + 5, hx0 + 5, hy0 + 6, GOLD_HI)
        rect(img, hx0 + 7, hy0 + 5, hx0 + 8, hy0 + 6, GOLD_HI)
        rect(img, hx0 + 6, hy0 + 7, hx0 + 8, hy0 + 8, RED_SH)
        px(img, hx0 + 7, hy0 + 7, WHITE_PURE)


def _draw_belt_mask(
    belt: Image.Image,
    x0: int,
    y0: int,
    x1: int,
    y1: int,
    knot_x: int,
    tail1: Sequence[Tuple[int, int]],
    tail2: Sequence[Tuple[int, int]],
) -> None:
    """Draw pure tintable belt mask onto hero_belt_overlay frame."""
    rect(belt, x0, y0, x1, y1, BELT_BASE)
    rect(belt, x0, y1, x1, y1, BELT_SH)
    # Central knot
    rect(belt, knot_x - 1, y0, knot_x + 1, y1 + 1, BELT_BASE)
    px(belt, knot_x, y1, BELT_SH)
    # Tails
    for i in range(len(tail1) - 1):
        line(belt, tail1[i][0], tail1[i][1], tail1[i + 1][0], tail1[i + 1][1], BELT_SH, 1)
    for i in range(len(tail2) - 1):
        line(belt, tail2[i][0], tail2[i][1], tail2[i + 1][0], tail2[i + 1][1], BELT_BASE, 1)
    if tail1:
        px(belt, tail1[-1][0], tail1[-1][1], BELT_DP)
    if tail2:
        px(belt, tail2[-1][0], tail2[-1][1], BELT_SH)


def _draw_dobok_torso(img: Image.Image, x0: int, y0: int, w: int = 10, h: int = 7) -> None:
    rect(img, x0, y0, x0 + w - 1, y0 + h - 1, WHITE)
    rect(img, x0, y0 + h - 2, x0 + w - 1, y0 + h - 1, WHITE_SH)
    rect(img, x0, y0, x0 + 1, y0 + h - 1, WHITE_SH)
    # Iconic Taekwondo V-neck collar
    line(img, x0 + w // 2 - 2, y0, x0 + w // 2 + 1, y0 + 3, INK)
    line(img, x0 + w - 2, y0, x0 + w // 2 + 1, y0 + 3, INK)
    # Red/blue subtle Taegeuk lapel pip
    px(img, x0 + w // 2 + 1, y0 + 2, RED)
    px(img, x0 + w // 2, y0 + 2, BLUE)
    # Highlight on chest
    px(img, x0 + 3, y0 + 1, WHITE_PURE)
    px(img, x0 + 4, y0 + 2, WHITE_PURE)


def _draw_arm(
    img: Image.Image,
    sx: int,
    sy: int,
    hx_: int,
    hy_: int,
    wrap: RGBA = RED,
) -> None:
    line(img, sx, sy, hx_, hy_, WHITE, 3)
    # Shade underside
    px(img, (sx + hx_) // 2, (sy + hy_) // 2 + 1, WHITE_SH)
    # Wrist wrap + fist
    px(img, hx_ - (1 if hx_ > sx else -1), hy_, wrap)
    ellipse(img, hx_, hy_, 1.4, 1.4, SKIN)
    px(img, hx_, hy_ - 1 if hy_ > 0 else hy_, SKIN_HI)


def _draw_leg(
    img: Image.Image,
    sx: int,
    sy: int,
    fx: int,
    fy: int,
    thick: int = 3,
    foot_dx: int = 2,
) -> None:
    line(img, sx, sy, fx, fy, WHITE, thick)
    # Billowing shade line
    line(img, sx, sy + 1, (sx + fx) // 2, (sy + fy) // 2 + 1, WHITE_SH, 1)
    # Bare athletic foot
    rect(img, fx, fy - 1, fx + foot_dx, fy + 1, SKIN)
    px(img, fx + foot_dx, fy, SKIN_HI)


def build_hero_frame(name: str) -> Tuple[Image.Image, Image.Image]:
    body = new_canvas(32, 32)
    belt = new_canvas(32, 32)
    fx = new_canvas(32, 32)  # Motion arcs / aura placed around body without heavy ink outline

    if name in ("idle", "idle2"):
        dy = 0 if name == "idle" else 1
        # Back leg
        _draw_leg(body, 12, 21 + dy, 9, 28, 3, 2)
        # Front leg
        _draw_leg(body, 18, 21 + dy, 21, 28, 3, 2)
        # Back arm guard (extended forward)
        _draw_arm(body, 19, 15 + dy, 24, 14 + dy, BLUE)
        # Torso
        _draw_dobok_torso(body, 11, 13 + dy, 10, 8)
        # Neutral belt base under overlay
        rect(body, 11, 19 + dy, 20, 21 + dy, WHITE_DP)
        _draw_belt_mask(belt, 11, 19 + dy, 20, 20 + dy, 16, [(15, 21 + dy), (12, 24 + dy)], [(17, 21 + dy), (19, 24 + dy)])
        # Front arm guard pulled cleanly to side so silhouette pops
        _draw_arm(body, 11, 15 + dy, 7, 17 + dy, RED)
        # Head
        _draw_hero_head(body, 11, 4 + dy, "fierce", tail_dx=-1, tail_dy=(0 if dy == 0 else -1))

    elif name in ("run1", "run2", "run3", "run4"):
        phase = int(name[-1]) - 1
        bob = [0, 1, 0, 1][phase]
        tx0 = 11 if phase in (0, 2) else 12
        if phase == 0:
            _draw_leg(body, 13, 20 + bob, 6, 27, 3, 2)
            _draw_leg(body, 17, 20 + bob, 22, 28, 3, 2)
            _draw_arm(body, 18, 14 + bob, 24, 15 + bob, BLUE)
            _draw_dobok_torso(body, tx0, 13 + bob, 10, 7)
            _draw_arm(body, 12, 15 + bob, 7, 18 + bob, RED)
        elif phase == 1:
            _draw_leg(body, 14, 20 + bob, 11, 28, 3, 2)
            _draw_leg(body, 17, 20 + bob, 20, 26, 3, 2)
            _draw_arm(body, 17, 14 + bob, 23, 16 + bob, BLUE)
            _draw_dobok_torso(body, tx0, 13 + bob, 10, 7)
            _draw_arm(body, 12, 15 + bob, 8, 18 + bob, RED)
        elif phase == 2:
            _draw_leg(body, 14, 20 + bob, 23, 27, 3, 2)
            _draw_leg(body, 16, 20 + bob, 8, 28, 3, 2)
            _draw_arm(body, 17, 14 + bob, 9, 16 + bob, BLUE)
            _draw_dobok_torso(body, tx0, 13 + bob, 10, 7)
            _draw_arm(body, 18, 15 + bob, 24, 15 + bob, RED)
        else:
            _draw_leg(body, 13, 20 + bob, 19, 27, 3, 2)
            _draw_leg(body, 17, 20 + bob, 13, 28, 3, 2)
            _draw_arm(body, 12, 15 + bob, 8, 16 + bob, BLUE)
            _draw_dobok_torso(body, tx0, 13 + bob, 10, 7)
            _draw_arm(body, 19, 15 + bob, 24, 16 + bob, RED)
        rect(body, tx0, 19 + bob, tx0 + 9, 20 + bob, WHITE_DP)
        _draw_belt_mask(
            belt,
            tx0,
            19 + bob,
            tx0 + 9,
            20 + bob,
            tx0 + 5,
            [(tx0 + 3, 21 + bob), (tx0 - 4, 23 + bob)],
            [(tx0 + 4, 21 + bob), (tx0 - 2, 25 + bob)],
        )
        _draw_hero_head(body, 12, 4 + bob, "fierce", tail_dx=-2, tail_dy=-1 if bob else 0)

    elif name == "dash":
        # Low sleek horizontal dash lunge!
        line(fx, 1, 14, 10, 14, CYAN_HI, 1)
        line(fx, 0, 18, 9, 18, WHITE_PURE, 1)
        line(fx, 2, 22, 11, 22, BLUE_HI, 1)
        _draw_leg(body, 13, 21, 5, 26, 3, 2)
        _draw_leg(body, 17, 21, 24, 25, 3, 2)
        _draw_dobok_torso(body, 12, 14, 10, 7)
        rect(body, 12, 19, 21, 20, WHITE_DP)
        _draw_belt_mask(belt, 12, 19, 21, 20, 17, [(12, 20), (4, 21)], [(13, 21), (5, 23)])
        _draw_arm(body, 13, 16, 7, 17, RED)
        _draw_arm(body, 20, 15, 25, 16, BLUE)
        _draw_hero_head(body, 15, 6, "fierce", tail_dx=-3, tail_dy=1)

    elif name == "hurt":
        # Knockback recoil
        _draw_leg(body, 14, 21, 11, 28, 3, 2)
        _draw_leg(body, 19, 21, 23, 27, 3, 2)
        _draw_arm(body, 11, 15, 5, 12, RED)
        _draw_dobok_torso(body, 10, 14, 10, 7)
        rect(body, 10, 19, 19, 20, WHITE_DP)
        _draw_belt_mask(belt, 10, 19, 19, 20, 15, [(15, 21), (18, 25)], [(13, 21), (10, 24)])
        _draw_arm(body, 19, 15, 25, 13, BLUE)
        _draw_hero_head(body, 8, 5, "hurt", tail_dx=1, tail_dy=-1)
        # Impact stars
        px(fx, 24, 7, GOLD_HI)
        px(fx, 25, 6, GOLD)
        px(fx, 26, 8, WHITE_PURE)

    elif name == "kick1":
        # Ap Chagi: crisp straight horizontal front kick
        _draw_leg(body, 12, 20, 10, 28, 3, 2)
        _draw_dobok_torso(body, 9, 13, 9, 7)
        rect(body, 9, 19, 18, 20, WHITE_DP)
        _draw_belt_mask(belt, 9, 19, 18, 20, 14, [(13, 21), (8, 23)], [(15, 21), (11, 25)])
        _draw_leg(body, 15, 19, 26, 17, 4, 2)
        _draw_arm(body, 11, 15, 6, 14, RED)
        _draw_arm(body, 16, 15, 20, 13, BLUE)
        _draw_hero_head(body, 9, 4, "shout", tail_dx=-2, tail_dy=0)
        # Crisp snap swoosh arc
        line(fx, 19, 14, 30, 15, WHITE_PURE, 2)
        line(fx, 20, 20, 29, 19, CYAN_HI, 1)
        px(fx, 30, 17, GOLD_HI)

    elif name == "kick2":
        # Dollyo Chagi: wide sweeping roundhouse kick upward!
        _draw_leg(body, 12, 20, 11, 28, 3, 2)
        _draw_dobok_torso(body, 8, 13, 10, 7)
        rect(body, 8, 19, 17, 20, WHITE_DP)
        _draw_belt_mask(belt, 8, 19, 17, 20, 13, [(12, 21), (6, 22)], [(13, 21), (7, 25)])
        _draw_leg(body, 15, 18, 26, 11, 4, 2)
        _draw_arm(body, 10, 15, 5, 18, RED)
        _draw_arm(body, 15, 14, 18, 17, BLUE)
        _draw_hero_head(body, 8, 4, "shout", tail_dx=-2, tail_dy=1)
        # Wide 130° golden-white crescent arc
        arc_band(fx, 15, 17, 10, 15, -55, 50, WHITE_PURE)
        arc_band(fx, 15, 17, 12, 15, -45, 35, GOLD_HI)

    elif name == "kick3":
        # Dwi Chagi: spinning back thrust heavy kick!
        _draw_leg(body, 12, 20, 9, 28, 3, 2)
        _draw_dobok_torso(body, 8, 14, 10, 7)
        rect(body, 8, 19, 17, 20, WHITE_DP)
        _draw_belt_mask(belt, 8, 19, 17, 20, 12, [(11, 21), (4, 19)], [(12, 21), (6, 24)])
        _draw_leg(body, 14, 18, 27, 16, 4, 2)
        _draw_arm(body, 10, 16, 5, 14, BLUE)
        _draw_arm(body, 15, 16, 11, 12, RED)
        _draw_hero_head(body, 9, 5, "shout", tail_dx=-2, tail_dy=-1)
        # Blazing crimson + gold heavy shockwave crescent & speed lines!
        arc_band(fx, 18, 17, 9, 13, -48, 48, RED_HI)
        arc_band(fx, 19, 17, 10, 12, -35, 35, GOLD_HI)
        line(fx, 22, 16, 31, 16, WHITE_PURE, 1)
        px(fx, 31, 14, RED_HI)
        px(fx, 31, 18, RED_HI)

    elif name == "dash_kick":
        # Twio Yop Chagi: airborne flying side kick!
        _draw_leg(body, 12, 16, 7, 19, 3, 1)  # Tucked rear leg
        _draw_leg(body, 14, 15, 27, 14, 4, 2)  # Extended flying side kick
        _draw_dobok_torso(body, 6, 10, 9, 7)
        rect(body, 6, 15, 15, 16, WHITE_DP)
        _draw_belt_mask(belt, 6, 15, 15, 16, 11, [(6, 16), (1, 14)], [(7, 17), (2, 19)])
        _draw_arm(body, 8, 12, 3, 14, RED)
        _draw_arm(body, 13, 11, 18, 9, BLUE)
        _draw_hero_head(body, 5, 2, "shout", tail_dx=-2, tail_dy=1)
        # Taegeuk blue+red speed trail streaks
        line(fx, 0, 12, 12, 12, BLUE_HI, 1)
        line(fx, 1, 16, 14, 16, RED_HI, 1)
        line(fx, 18, 11, 31, 14, WHITE_PURE, 2)
        line(fx, 19, 18, 30, 15, GOLD_HI, 1)

    elif name in ("special", "special2"):
        flip = name == "special2"
        # Momdollyo Chagi: spinning airborne tornado kick!
        _draw_leg(body, 14, 19, 10 if not flip else 21, 26, 3, 2)
        _draw_leg(body, 16, 17, 25 if not flip else 6, 14, 4, 2 if not flip else -2)
        _draw_dobok_torso(body, 11, 12, 10, 7)
        rect(body, 11, 17, 20, 18, WHITE_DP)
        _draw_belt_mask(
            belt, 11, 17, 20, 18, 15 if not flip else 16,
            [(13, 18), (5 if not flip else 26, 17)],
            [(16, 19), (8 if not flip else 23, 22)],
        )
        _draw_arm(body, 11, 14, 6 if not flip else 25, 11, RED)
        _draw_arm(body, 20, 14, 25 if not flip else 7, 17, BLUE)
        _draw_hero_head(body, 11, 3, "shout", tail_dx=(-2 if not flip else 2), tail_dy=0)
        # 360 whirlwind rings
        if not flip:
            arc_band(fx, 16, 18, 11, 14, -20, 170, GOLD_HI)
            arc_band(fx, 16, 18, 12, 15, 140, 320, BLUE_HI)
            arc_band(fx, 16, 14, 10, 13, -160, 20, RED_HI)
        else:
            arc_band(fx, 16, 18, 11, 14, 160, 350, RED_HI)
            arc_band(fx, 16, 18, 12, 15, -40, 140, CYAN_HI)
            arc_band(fx, 16, 14, 10, 13, 20, 200, GOLD_HI)

    elif name == "ki":
        # Kihap palm thrust + Taegeuk energy flare!
        _draw_leg(body, 11, 20, 7, 28, 3, 2)
        _draw_leg(body, 17, 20, 21, 28, 3, 2)
        _draw_dobok_torso(body, 10, 13, 10, 7)
        rect(body, 10, 19, 19, 20, WHITE_DP)
        _draw_belt_mask(belt, 10, 19, 19, 20, 15, [(14, 21), (8, 24)], [(16, 21), (11, 25)])
        _draw_arm(body, 12, 15, 22, 15, BLUE)
        _draw_arm(body, 18, 15, 23, 17, RED)
        _draw_hero_head(body, 10, 4, "shout", tail_dx=-2, tail_dy=-1)
        # Blazing Taegeuk Ki orb at palms
        ellipse(fx, 26, 16, 4.5, 4.5, BLUE_HI)
        ellipse(fx, 26, 15, 3.2, 2.5, RED_HI)
        ellipse(fx, 26, 16, 2.0, 2.0, WHITE_PURE)
        px(fx, 30, 12, GOLD_HI)
        px(fx, 30, 20, CYAN_HI)

    elif name == "fury":
        # Taegeuk Fury supercharged stance with golden/red/blue flame aura!
        ellipse(fx, 16, 16, 13, 14, GOLD_HI)
        ellipse(fx, 16, 17, 11, 12, RED_HI)
        ellipse(fx, 16, 18, 9, 10, BLUE_HI)
        # Flame spikes
        poly(fx, [(6, 15), (9, 5), (12, 14)], GOLD_HI)
        poly(fx, [(18, 13), (22, 3), (25, 14)], GOLD_HI)
        poly(fx, [(12, 11), (16, 1), (20, 11)], WHITE_PURE)
        _draw_leg(body, 12, 20, 8, 28, 3, 2)
        _draw_leg(body, 19, 20, 23, 28, 3, 2)
        _draw_dobok_torso(body, 11, 13, 10, 7)
        rect(body, 11, 19, 20, 20, WHITE_DP)
        _draw_belt_mask(belt, 11, 19, 20, 20, 16, [(14, 21), (7, 22)], [(17, 21), (24, 22)])
        _draw_arm(body, 12, 15, 6, 11, RED)
        _draw_arm(body, 20, 15, 25, 11, BLUE)
        _draw_hero_head(body, 11, 4, "fury", tail_dx=-2, tail_dy=-2)

    outlined = add_outline(body, INK)
    final = composite_above(fx, outlined)
    return final, belt


def generate_hero_sheets() -> Dict:
    frames = [
        "idle", "idle2", "run1", "run2", "run3", "run4", "dash", "hurt",
        "kick1", "kick2", "kick3", "dash_kick", "special", "special2", "ki", "fury",
    ]
    cols, rows = 8, 2
    fw, fh = 32, 32
    sheet = new_canvas(cols * fw, rows * fh)
    belt_sheet = new_canvas(cols * fw, rows * fh)
    manifest_frames: Dict[str, Dict] = {}

    for idx, name in enumerate(frames):
        col = idx % cols
        row = idx // cols
        x, y = col * fw, row * fh
        frame_img, belt_img = build_hero_frame(name)
        sheet.alpha_composite(frame_img, (x, y))
        belt_sheet.alpha_composite(belt_img, (x, y))
        manifest_frames[name] = {
            "col": col, "row": row, "x": x, "y": y, "w": fw, "h": fh,
            "anchor": [16, 29],
        }

    sheet.save(IMG_DIR / "hero_sheet.png")
    belt_sheet.save(IMG_DIR / "hero_belt_overlay.png")
    return {
        "hero_sheet": {
            "file": "hero_sheet.png",
            "width": sheet.width,
            "height": sheet.height,
            "frameWidth": fw,
            "frameHeight": fh,
            "cols": cols,
            "rows": rows,
            "frames": manifest_frames,
            "animations": {
                "idle": ["idle", "idle2"],
                "run": ["run1", "run2", "run3", "run4"],
                "dash": ["dash"],
                "hurt": ["hurt"],
                "kick1": ["kick1"],
                "kick2": ["kick2"],
                "kick3": ["kick3"],
                "dash_kick": ["dash_kick"],
                "special": ["special", "special2"],
                "ki": ["ki"],
                "fury": ["fury"],
            },
        },
        "hero_belt_overlay": {
            "file": "hero_belt_overlay.png",
            "width": belt_sheet.width,
            "height": belt_sheet.height,
            "frameWidth": fw,
            "frameHeight": fh,
            "cols": cols,
            "rows": rows,
            "note": "Exact matching grayscale tint mask; render over hero_sheet with BlendMode.modulate using BeltRank color.",
            "frames": manifest_frames,
        },
    }


# ---------------------------------------------------------------------------
# Enemies & Bosses spritesheet (384x304)
# ---------------------------------------------------------------------------

def draw_enemy_32(kind: str, pose: str) -> Image.Image:
    body = new_canvas(32, 32)
    fx = new_canvas(32, 32)
    fx_top = new_canvas(32, 32)

    bob = 1 if pose in ("run2",) else 0
    # Distinct color-coded defeat silhouettes with puff clouds
    if pose == "die":
        cloth_map = {
            "recruta": (hx("#2B334D"), RED),
            "arqueiro": (hx("#3E2C59"), GOLD),
            "monge": (hx("#9C6028"), JADE),
            "assassino": (hx("#175946"), BAMBOO_HI),
        }
        cloth, accent = cloth_map.get(kind, (hx("#2A3044"), GOLD))
        ellipse(fx, 16, 22, 10, 5, hx("#525870"))
        ellipse(fx, 11, 18, 4.5, 3.5, WHITE_PURE)
        ellipse(fx, 21, 17, 4.0, 3.2, WHITE_SH)
        ellipse(fx, 16, 15, 3.2, 2.5, WHITE_PURE)
        rect(body, 7, 23, 24, 27, cloth)
        rect(body, 12, 22, 19, 24, accent)
        px(fx, 13, 12, GOLD_HI)
        px(fx, 20, 11, WHITE_PURE)
        px(fx, 9, 14, accent)
        return composite_above(fx, add_outline(body, INK))

    if kind == "recruta":
        # Recruta Sombrio: dark indigo/charcoal dobok, crimson eyes & headband
        dark = hx("#2B334D")
        dark_sh = hx("#1D2235")
        dark_hi = hx("#47557D")
        leg_l = 10 if pose == "run1" else (14 if pose == "run2" else 11)
        leg_r = 22 if pose == "run1" else (18 if pose == "run2" else 21)
        lean = 2 if pose == "attack" else (-2 if pose in ("windup", "hurt") else 0)
        line(body, 13, 20 + bob, leg_l, 28, dark, 3)
        line(body, 18, 20 + bob, leg_r, 28, dark, 3)
        rect(body, leg_l, 27, leg_l + 2, 28, SKIN_SH)
        rect(body, leg_r, 27, leg_r + 2, 28, SKIN_SH)
        rect(body, 11 + lean, 13 + bob, 20 + lean, 20 + bob, dark)
        rect(body, 11 + lean, 18 + bob, 20 + lean, 20 + bob, dark_sh)
        rect(body, 11 + lean, 19 + bob, 20 + lean, 20 + bob, RED)
        px(body, 14 + lean, 15 + bob, dark_hi)
        # Head with shadow mask & fierce crimson slit eyes
        rect(body, 11 + lean, 5 + bob, 20 + lean, 12 + bob, hx("#191D2B"))
        rect(body, 13 + lean, 8 + bob, 20 + lean, 10 + bob, SKIN_SH)
        rect(body, 10 + lean, 4 + bob, 21 + lean, 6 + bob, hx("#191D2B"))
        rect(body, 10 + lean, 7 + bob, 21 + lean, 8 + bob, RED)
        line(body, 10 + lean, 7 + bob, 5 + lean, 8 + bob, RED_SH, 1)
        # Lower shadow cloth mask
        rect(body, 11 + lean, 11 + bob, 20 + lean, 12 + bob, hx("#1E2436"))
        # Glowing fierce crimson eyes
        rect(body, 14 + lean, 9 + bob, 16 + lean, 9 + bob, RED_HI)
        px(body, 16 + lean, 10 + bob, WHITE_PURE)
        rect(body, 18 + lean, 9 + bob, 20 + lean, 9 + bob, RED_HI)
        px(body, 19 + lean, 10 + bob, WHITE_PURE)
        if pose == "attack":
            line(body, 18, 15, 27, 16, dark, 3)
            ellipse(body, 27, 16, 2, 2, SKIN_SH)
            line(fx, 24, 11, 31, 16, RED_HI, 2)
            line(fx, 24, 21, 31, 16, ORANGE_HI, 1)
        elif pose == "windup":
            line(body, 11, 15, 6, 12, dark, 3)
            ellipse(body, 6, 12, 2, 2, SKIN_SH)
            # Clear unoccluded telegraph gleam on fx_top!
            ellipse(fx_top, 21, 5, 2.5, 2.5, RED_HI)
            line(fx_top, 17, 5, 25, 5, RED_HI)
            line(fx_top, 21, 1, 21, 9, RED_HI)
            ellipse(fx_top, 21, 5, 1.2, 1.2, WHITE_PURE)
        else:
            line(body, 12 + lean, 15 + bob, 16 + lean, 16 + bob, dark, 3)
            line(body, 19 + lean, 15 + bob, 23 + lean, 14 + bob, dark_hi, 2)
            ellipse(body, 23 + lean, 14 + bob, 1.5, 1.5, SKIN_SH)

    elif kind == "arqueiro":
        # Arqueiro Espiritual: Korean gungdo archer with wide black gat hat & crimson spirit bow
        robe = hx("#3E2C59")
        robe_hi = hx("#694C96")
        robe_sh = hx("#261A38")
        leg_l = 11 if pose == "run1" else 13
        leg_r = 21 if pose == "run1" else 18
        line(body, 14, 21 + bob, leg_l, 28, robe_sh, 3)
        line(body, 17, 21 + bob, leg_r, 28, robe_sh, 3)
        poly(body, [(10, 21 + bob), (12, 13 + bob), (20, 13 + bob), (22, 21 + bob)], robe)
        rect(body, 11, 18 + bob, 20, 19 + bob, GOLD_SH)
        px(body, 14, 15 + bob, robe_hi)
        # Head + Joseon wide-brimmed black gat hat!
        rect(body, 12, 8 + bob, 19, 13 + bob, hx("#2B2336"))
        px(body, 15, 10 + bob, RED_HI)
        px(body, 18, 10 + bob, RED_HI)
        rect(body, 12, 2 + bob, 19, 7 + bob, hx("#222633"))
        rect(body, 7, 7 + bob, 24, 8 + bob, hx("#222633"))
        rect(body, 9, 7 + bob, 22, 7 + bob, hx("#434C63"))
        rect(body, 12, 6 + bob, 19, 6 + bob, RED)  # Crimson hat band
        # Curved spirit bow
        bx = 23 if pose in ("aim", "shoot") else 21
        arc_band(body, bx - 4, 15 + bob, 4, 6, -65, 65, GOLD)
        line(body, bx - 2, 10 + bob, bx - 2, 20 + bob, WHITE_PURE if pose == "aim" else hx("#B5C2D6"), 1)
        if pose == "aim":
            line(fx, 18, 15 + bob, 31, 15 + bob, RED_HI, 1)
            px(fx, 31, 15 + bob, WHITE_PURE)
            px(fx, 29, 13 + bob, RED_HI)
            px(fx, 29, 17 + bob, RED_HI)
        elif pose == "shoot":
            line(fx, 22, 15 + bob, 31, 15 + bob, ORANGE_HI, 2)
            px(fx, 31, 15 + bob, WHITE_PURE)

    elif kind == "monge":
        # Monge de Escudo: heavy stout monk with brass prayer beads & iron-rimmed jade shield
        robe = hx("#9C6028")
        robe_hi = hx("#C98842")
        robe_sh = hx("#693D17")
        leg_l = 10 if pose == "run1" else 11
        leg_r = 21 if pose == "run2" else 20
        line(body, 12, 21 + bob, leg_l, 28, robe_sh, 4)
        line(body, 19, 21 + bob, leg_r, 28, robe_sh, 4)
        rect(body, 8, 12 + bob, 21, 22 + bob, robe)
        rect(body, 8, 19 + bob, 21, 22 + bob, robe_sh)
        rect(body, 10, 13 + bob, 14, 17 + bob, robe_hi)
        # Prayer beads around neck
        for bx in (11, 13, 15, 17, 19):
            px(body, bx, 13 + bob + (1 if bx == 15 else 0), GOLD_HI)
        # Shaved round head
        ellipse(body, 15, 8 + bob, 4.5, 4.2, SKIN)
        rect(body, 12, 5 + bob, 16, 6 + bob, SKIN_HI)
        rect(body, 13, 8 + bob, 15, 9 + bob, INK)
        rect(body, 17, 8 + bob, 18, 9 + bob, INK)
        # Heavy wooden-jade-iron shield held on right!
        sx = 22 if pose == "guard" else (24 if pose == "attack" else 20)
        rect(body, sx - 2, 10 + bob, sx + 4, 24 + bob, JADE)
        rect(body, sx - 2, 10 + bob, sx + 4, 11 + bob, hx("#95A5BA"))
        rect(body, sx - 2, 23 + bob, sx + 4, 24 + bob, hx("#5A687D"))
        rect(body, sx - 2, 10 + bob, sx - 1, 24 + bob, hx("#7A8B9E"))
        rect(body, sx + 3, 10 + bob, sx + 4, 24 + bob, hx("#5A687D"))
        rect(body, sx, 15 + bob, sx + 2, 18 + bob, GOLD)
        px(body, sx + 1, 16 + bob, GOLD_HI)
        if pose == "attack":
            line(fx, sx + 5, 12, sx + 7, 22, GOLD_HI, 1)

    elif kind == "assassino":
        # Assassino do Bambu: emerald cloak, mask, straw bamboo hat/hood, dual blades
        cloak = hx("#175946")
        cloak_hi = hx("#2DA37E")
        cloak_sh = hx("#0D3328")
        if pose == "blink":
            # Semi-transparent green spirit afterimage blink!
            line(fx, 4, 10, 26, 10, BAMBOO_HI, 1)
            line(fx, 2, 18, 28, 18, CYAN_HI, 1)
            line(fx, 6, 25, 24, 25, BAMBOO, 1)
        leg_l = 9 if pose == "run1" else 13
        leg_r = 23 if pose == "run1" else 19
        line(body, 13, 20 + bob, leg_l, 28, cloak_sh, 2)
        line(body, 18, 20 + bob, leg_r, 28, cloak_sh, 2)
        poly(body, [(9, 21 + bob), (12, 13 + bob), (20, 13 + bob), (22, 21 + bob)], cloak)
        line(body, 11, 14 + bob, 19, 20 + bob, cloak_hi, 1)
        # Hooded head + mask + bright green eyes
        ellipse(body, 15.5, 8.5 + bob, 4.5, 4.2, cloak)
        rect(body, 13, 8 + bob, 19, 12 + bob, cloak_sh)
        px(body, 15, 9 + bob, BAMBOO_HI)
        px(body, 18, 9 + bob, BAMBOO_HI)
        # Conical bamboo/jade edge accent
        poly(body, [(8, 7 + bob), (15, 2 + bob), (23, 7 + bob)], hx("#BFA356"))
        line(body, 8, 7 + bob, 23, 7 + bob, hx("#7D662A"), 1)
        # Dual short blades
        if pose == "attack":
            line(body, 19, 15, 29, 11, hx("#DCE9F7"), 2)
            line(body, 17, 19, 28, 21, hx("#DCE9F7"), 2)
            arc_band(fx, 18, 16, 9, 13, -45, 45, BAMBOO_HI)
        else:
            line(body, 10, 17 + bob, 5, 21 + bob, hx("#C9D6E6"), 1)
            line(body, 21, 16 + bob, 26, 19 + bob, hx("#DCE9F7"), 1)

    elif kind == "dummy":
        # Wooden Dojang Training Dummy (mook jong) with straw wrap & red target chest!
        lean = -2 if pose == "hit_left" else (2 if pose == "hit_right" else 0)
        # Heavy wooden cross-stand base
        rect(body, 7, 25, 24, 28, WOOD_3)
        rect(body, 9, 24, 22, 26, WOOD_0)
        if pose == "broken":
            rect(body, 14, 19, 17, 25, WOOD_2)
            poly(body, [(12, 21), (18, 16), (22, 20), (16, 24)], WOOD_1)
            px(fx, 10, 15, hx("#E5CC7C"))
            px(fx, 22, 13, hx("#E5CC7C"))
            return composite_above(fx, add_outline(body, INK))
        # Central trunk
        rect(body, 12 + lean, 12, 19 + lean, 25, WOOD_0)
        rect(body, 12 + lean, 12, 13 + lean, 25, WOOD_1)
        rect(body, 18 + lean, 12, 19 + lean, 25, WOOD_2)
        # Wooden arms sticking sideways
        rect(body, 6 + lean, 14, 12 + lean, 16, WOOD_1)
        rect(body, 19 + lean, 16, 25 + lean, 18, WOOD_1)
        # Straw-wrapped chest target with red bullseye
        rect(body, 11 + lean, 13, 20 + lean, 20, hx("#E5CC7C"))
        rect(body, 11 + lean, 15, 20 + lean, 15, hx("#B39647"))
        rect(body, 11 + lean, 18, 20 + lean, 18, hx("#B39647"))
        ellipse(body, 15.5 + lean, 16.5, 2.5, 2.5, RED)
        px(body, 15 + lean, 16, WHITE_PURE)
        # Head bobber
        ellipse(body, 15.5 + lean, 8.5, 4.0, 4.0, WOOD_0)
        rect(body, 13 + lean, 5, 16 + lean, 6, WOOD_1)
        rect(body, 12 + lean, 8, 19 + lean, 9, RED)  # Cute headband
        if pose in ("hit_left", "hit_right"):
            px(fx, 15 + lean * 2, 4, GOLD_HI)
            px(fx, 8 if lean > 0 else 23, 14, WHITE_PURE)

    if pose == "hurt":
        # Flash indicator sparks
        px(fx, 25, 8, GOLD_HI)
        px(fx, 6, 12, WHITE_PURE)

    outlined = add_outline(body, INK)
    return composite_above(composite_above(fx, outlined), fx_top)


def draw_boss_48(kind: str, pose: str) -> Image.Image:
    body = new_canvas(48, 48)
    fx = new_canvas(48, 48)
    fx_top = new_canvas(48, 48)
    bob = 1 if pose == "run2" else 0

    if pose == "die":
        ellipse(fx, 24, 34, 16, 8, hx("#434C63"))
        ellipse(fx, 16, 28, 8, 7, RED_HI if kind == "guarda_real" else CYAN_HI)
        ellipse(fx, 32, 30, 7, 6, GOLD_HI)
        rect(body, 10, 32, 38, 40, hx("#2B3247"))
        rect(body, 14, 28, 25, 36, GOLD_SH)
        return composite_above(fx, add_outline(body, INK))

    if kind == "guarda_real":
        # Guarda Real Mini-Boss: ornate Joseon crimson royal armor, feathered jeollip hat, long halberd spear!
        armor = RED
        armor_hi = RED_HI
        armor_sh = RED_SH
        trim = GOLD
        lean = 4 if pose == "charge" else (-2 if pose in ("windup", "hurt") else 0)
        # Cape fluttering behind
        poly(body, [(15 + lean, 16 + bob), (6 + lean, 36), (16 + lean, 39), (22 + lean, 22)], RED_SH)
        # Armored greaves & boots
        l_off = -5 if pose == "run1" else 0
        r_off = 5 if pose == "run1" else 0
        line(body, 20 + lean, 31 + bob, 16 + l_off + lean, 42, hx("#262D42"), 5)
        line(body, 27 + lean, 31 + bob, 31 + r_off + lean, 42, hx("#262D42"), 5)
        rect(body, 14 + l_off + lean, 40, 19 + l_off + lean, 43, GOLD_SH)
        rect(body, 29 + r_off + lean, 40, 34 + r_off + lean, 43, GOLD_SH)
        # Royal chestplate
        rect(body, 15 + lean, 18 + bob, 31 + lean, 33 + bob, armor)
        rect(body, 15 + lean, 28 + bob, 31 + lean, 33 + bob, armor_sh)
        rect(body, 17 + lean, 19 + bob, 22 + lean, 26 + bob, armor_hi)
        # Gold armored tassets & belt
        rect(body, 14 + lean, 28 + bob, 32 + lean, 30 + bob, trim)
        rect(body, 21 + lean, 27 + bob, 25 + lean, 31 + bob, GOLD_HI)
        # Shoulder pauldrons
        ellipse(body, 15 + lean, 19 + bob, 4.5, 4.0, trim)
        ellipse(body, 31 + lean, 19 + bob, 4.5, 4.0, trim)
        # Gold armored breastplate medallion
        ellipse(body, 23 + lean, 23 + bob, 2.5, 2.5, GOLD_HI)
        px(body, 23 + lean, 23 + bob, RED_HI)
        # Fierce rounded face + feathered jeollip helmet
        rect(body, 19 + lean, 9 + bob, 27 + lean, 16 + bob, SKIN)
        rect(body, 20 + lean, 17 + bob, 26 + lean, 17 + bob, SKIN_SH)
        rect(body, 19 + lean, 14 + bob, 20 + lean, 16 + bob, SKIN_SH)
        # Angry brows & intense eyes
        line(body, 21 + lean, 11 + bob, 23 + lean, 12 + bob, INK)
        line(body, 25 + lean, 12 + bob, 27 + lean, 11 + bob, INK)
        px(body, 22 + lean, 13 + bob, WHITE_PURE)
        px(body, 23 + lean, 13 + bob, INK)
        px(body, 26 + lean, 13 + bob, WHITE_PURE)
        px(body, 25 + lean, 13 + bob, INK)
        # Joseon warrior mustache/beard
        line(body, 21 + lean, 15 + bob, 27 + lean, 15 + bob, HAIR)
        rect(body, 22 + lean, 16 + bob, 25 + lean, 17 + bob, HAIR)
        # Royal crimson-gold helmet & plume
        rect(body, 14 + lean, 8 + bob, 33 + lean, 10 + bob, hx("#202536"))
        rect(body, 17 + lean, 4 + bob, 29 + lean, 8 + bob, hx("#2B334B"))
        rect(body, 17 + lean, 7 + bob, 29 + lean, 8 + bob, GOLD)
        poly(body, [(20 + lean, 4 + bob), (16 + lean, 0), (24 + lean, 2 + bob)], RED_HI)
        # Long Joseon halberd spear (woldo / chang)
        if pose == "charge":
            line(body, 10, 26, 44, 24, WOOD_2, 2)
            poly(body, [(39, 20), (47, 24), (39, 28)], hx("#E4F1FF"))
            line(fx, 30, 19, 47, 24, GOLD_HI, 2)
            line(fx, 30, 29, 47, 24, RED_HI, 1)
        elif pose == "sweep":
            line(body, 18, 28, 43, 15, WOOD_2, 2)
            poly(body, [(38, 12), (46, 13), (42, 20)], hx("#E4F1FF"))
            arc_band(fx, 24, 24, 17, 22, -70, 80, GOLD_HI)
            arc_band(fx, 24, 24, 15, 19, -55, 60, RED_HI)
        elif pose == "windup":
            line(body, 16, 20, 6, 36, WOOD_2, 2)
            poly(body, [(4, 32), (8, 41), (12, 34)], hx("#E4F1FF"))
        else:
            line(body, 32 + lean, 38, 35 + lean, 5, WOOD_2, 2)
            poly(body, [(32 + lean, 12), (36 + lean, 1), (39 + lean, 11)], hx("#E4F1FF"))
            px(body, 35 + lean, 12, RED)

    else:
        # Grão-Mestre Baekho (White Tiger Grandmaster) Phase 1 & Phase 2!
        is_p2 = kind == "baekho_p2"
        robe = hx("#F4F7FC") if not is_p2 else hx("#EAF4FF")
        robe_sh = hx("#BCCCE0") if not is_p2 else hx("#6BA6E8")
        stripe = hx("#1F263D") if not is_p2 else BLUE
        accent = GOLD if not is_p2 else CYAN_HI
        lean = 3 if pose == "dash_kick" else (-2 if pose == "hurt" else 0)

        if is_p2:
            # Blazing Phase 2 Spiritual Aura!
            ellipse(fx, 24, 25, 20, 21, BLUE_HI)
            ellipse(fx, 24, 26, 17, 18, CYAN)
            poly(fx, [(6, 26), (11, 6), (17, 20)], CYAN_HI)
            poly(fx, [(31, 20), (37, 4), (42, 26)], CYAN_HI)
            poly(fx, [(19, 14), (24, 1), (29, 14)], RED_HI)

        # Flowing white grandmaster coat tails (skip under airborne dash_kick)
        if pose != "dash_kick":
            poly(body, [(12 + lean, 28 + bob), (9 + lean, 40), (20 + lean, 39), (22 + lean, 29)], robe_sh)
        # Legs
        if pose == "dash_kick":
            line(body, 22, 29, 13, 36, robe_sh, 4)
            line(body, 25, 27, 42, 25, robe, 5)
            rect(body, 40, 23, 45, 27, SKIN)
            line(fx, 28, 20, 47, 25, CYAN_HI if is_p2 else GOLD_HI, 2)
            line(fx, 28, 30, 46, 26, RED_HI, 1)
        else:
            line(body, 19 + lean, 30 + bob, 14 + lean, 42, robe, 5)
            line(body, 27 + lean, 30 + bob, 32 + lean, 42, robe, 5)
            rect(body, 12 + lean, 41, 17 + lean, 43, hx("#1E2436"))
            rect(body, 30 + lean, 41, 35 + lean, 43, hx("#1E2436"))

        # Grandmaster muscular torso + tiger-striped shoulder trim
        rect(body, 14 + lean, 17 + bob, 32 + lean, 32 + bob, robe)
        rect(body, 14 + lean, 26 + bob, 32 + lean, 32 + bob, robe_sh)
        # Bold black-and-gold Taegeuk Grandmaster V-collar
        line(body, 18 + lean, 17 + bob, 24 + lean, 24 + bob, stripe, 2)
        line(body, 29 + lean, 17 + bob, 24 + lean, 24 + bob, stripe, 2)
        # Tiger stripes along flanks!
        line(body, 15 + lean, 20 + bob, 18 + lean, 22 + bob, stripe, 1)
        line(body, 15 + lean, 24 + bob, 19 + lean, 26 + bob, stripe, 1)
        line(body, 31 + lean, 20 + bob, 28 + lean, 22 + bob, stripe, 1)
        line(body, 31 + lean, 24 + bob, 27 + lean, 26 + bob, stripe, 1)
        # Black belt with imperial gold master stripes!
        rect(body, 14 + lean, 28 + bob, 32 + lean, 31 + bob, INK)
        rect(body, 22 + lean, 28 + bob, 25 + lean, 32 + bob, INK)
        line(body, 21 + lean, 31 + bob, 15 + lean, 38 + bob, INK, 2)
        line(body, 26 + lean, 31 + bob, 31 + lean, 38 + bob, INK, 2)
        px(body, 17 + lean, 36 + bob, accent)
        px(body, 29 + lean, 36 + bob, accent)
        # Arms
        if pose == "slam":
            line(body, 16, 19, 13, 10, robe, 4)
            line(body, 31, 19, 36, 32, robe, 4)
            ellipse(fx, 36, 36, 8, 4, CYAN_HI if is_p2 else GOLD_HI)
            ellipse(fx, 36, 36, 5, 2.5, WHITE_PURE)
        elif pose in ("wave", "cross_wave"):
            line(body, 16, 20, 8, 19, robe, 4)
            line(body, 30, 20, 40, 21, robe, 4)
            arc_band(fx, 28, 22, 12, 17, -60, 60, RED_HI)
            arc_band(fx, 28, 22, 10, 14, -40, 40, WHITE_PURE)
            if pose == "cross_wave":
                line(fx, 4, 24, 44, 24, GOLD_HI, 2)
                line(fx, 24, 4, 24, 44, CYAN_HI, 2)
        else:
            line(body, 15 + lean, 20 + bob, 11 + lean, 25 + bob, robe, 4)
            line(body, 31 + lean, 20 + bob, 36 + lean, 18 + bob, robe, 4)
            ellipse(body, 11 + lean, 25 + bob, 2.2, 2.2, SKIN)
            ellipse(body, 36 + lean, 18 + bob, 2.2, 2.2, SKIN)

        # Head: fierce White Tiger hair, flowing shaded beard, high-contrast eyes
        rect(body, 18 + lean, 8 + bob, 29 + lean, 17 + bob, SKIN)
        rect(body, 18 + lean, 14 + bob, 20 + lean, 16 + bob, SKIN_SH)
        # Wild white mane hair!
        poly(body, [(15 + lean, 10 + bob), (17 + lean, 2 + bob), (23 + lean, 7 + bob)], WHITE_PURE)
        poly(body, [(20 + lean, 7 + bob), (24 + lean, 1 + bob), (28 + lean, 7 + bob)], WHITE_PURE)
        poly(body, [(26 + lean, 7 + bob), (31 + lean, 2 + bob), (33 + lean, 10 + bob)], WHITE_SH)
        rect(body, 17 + lean, 6 + bob, 30 + lean, 8 + bob, RED if not is_p2 else CYAN)  # Headband
        # High-contrast fierce dark brows & glowing eye sockets
        line(body, 19 + lean, 10 + bob, 22 + lean, 11 + bob, INK, 1)
        line(body, 25 + lean, 11 + bob, 28 + lean, 10 + bob, INK, 1)
        rect(body, 20 + lean, 12 + bob, 22 + lean, 13 + bob, INK)
        rect(body, 25 + lean, 12 + bob, 27 + lean, 13 + bob, INK)
        eye_c = CYAN_HI if is_p2 else RED_HI
        px(body, 21 + lean, 12 + bob, eye_c)
        px(body, 26 + lean, 12 + bob, eye_c)
        px(body, 22 + lean, 12 + bob, WHITE_PURE)
        px(body, 27 + lean, 12 + bob, WHITE_PURE)
        # White martial beard with cool shadow lines
        poly(body, [(20 + lean, 15 + bob), (24 + lean, 23 + bob), (28 + lean, 15 + bob)], WHITE_SH)
        poly(body, [(21 + lean, 15 + bob), (24 + lean, 21 + bob), (27 + lean, 15 + bob)], WHITE_PURE)
        line(body, 22 + lean, 16 + bob, 26 + lean, 16 + bob, INK_SOFT)

    if pose == "windup":
        gleam_c = RED_HI if kind == "guarda_real" else (CYAN_HI if kind == "baekho_p2" else GOLD_HI)
        gx, gy = (30, 5) if kind == "guarda_real" else (24, 5)
        ellipse(fx_top, gx, gy, 3.8, 3.8, gleam_c)
        line(fx_top, gx - 7, gy, gx + 7, gy, gleam_c, 1)
        line(fx_top, gx, max(0, gy - 5), gx, gy + 7, gleam_c, 1)
        ellipse(fx_top, gx, gy, 1.8, 1.8, WHITE_PURE)
    if pose == "hurt":
        px(fx_top, 38, 12, GOLD_HI)
        px(fx_top, 10, 14, WHITE_PURE)

    return composite_above(composite_above(fx, add_outline(body, INK)), fx_top)


def generate_enemies_sheet() -> Dict:
    sheet = new_canvas(384, 304)
    entities: Dict[str, Dict] = {}

    small_rows = [
        ("recruta", 0, ["idle", "run1", "run2", "windup", "attack", "hurt", "die"]),
        ("arqueiro", 32, ["idle", "run1", "run2", "aim", "shoot", "hurt", "die"]),
        ("monge", 64, ["idle", "run1", "run2", "guard", "attack", "hurt", "die"]),
        ("assassino", 96, ["idle", "run1", "run2", "blink", "attack", "hurt", "die"]),
        ("dummy", 128, ["idle", "hit_left", "hit_right", "broken"]),
    ]
    for kind, y, poses in small_rows:
        frames_meta = {}
        for col, pose in enumerate(poses):
            x = col * 32
            sheet.alpha_composite(draw_enemy_32(kind, pose), (x, y))
            frames_meta[pose] = {"col": col, "row": y // 32, "x": x, "y": y, "w": 32, "h": 32, "anchor": [16, 29]}
        entities[kind] = {"frameWidth": 32, "frameHeight": 32, "frames": frames_meta}

    boss_rows = [
        ("guarda_real", 160, ["idle", "run1", "run2", "windup", "charge", "sweep", "hurt", "die"]),
        ("baekho_p1", 208, ["idle", "run1", "run2", "windup", "dash_kick", "slam", "wave", "hurt"]),
        ("baekho_p2", 256, ["idle", "run1", "run2", "windup", "dash_kick", "slam", "cross_wave", "die"]),
    ]
    for kind, y, poses in boss_rows:
        frames_meta = {}
        for col, pose in enumerate(poses):
            x = col * 48
            sheet.alpha_composite(draw_boss_48(kind, pose), (x, y))
            frames_meta[pose] = {"col": col, "row": (y - 160) // 48, "x": x, "y": y, "w": 48, "h": 48, "anchor": [24, 43]}
        entities[kind] = {"frameWidth": 48, "frameHeight": 48, "frames": frames_meta}

    sheet.save(IMG_DIR / "enemies_sheet.png")
    return {
        "enemies_sheet": {
            "file": "enemies_sheet.png",
            "width": sheet.width,
            "height": sheet.height,
            "entities": entities,
        }
    }


# ---------------------------------------------------------------------------
# Tiles & Korean Props spritesheet (256x256)
# ---------------------------------------------------------------------------

def make_wood_tile(variant: int, rng: random.Random) -> Image.Image:
    t = new_canvas(16, 16)
    rect(t, 0, 0, 15, 15, WOOD_0 if variant % 2 == 0 else hx("#AF6E38"))
    # Horizontal polished planks
    for py_ in (0, 4, 8, 12):
        line(t, 0, py_ + 3, 15, py_ + 3, WOOD_3)
        line(t, 0, py_, 15, py_, WOOD_1)
        # Plank vertical joints
        jx = (variant * 5 + py_ * 3) % 14 + 1
        line(t, jx, py_, jx, py_ + 3, WOOD_3)
        # Wood grain specular fleck
        gx = rng.randint(1, 13)
        px(t, gx, py_ + 1, hx("#DCA060"))
        px(t, gx + 1, py_ + 2, WOOD_2)
    return t


def make_stone_tile(base: RGBA, hi: RGBA, sh: RGBA, crack: RGBA, variant: int, rng: random.Random, moss: bool = False, frost: bool = False) -> Image.Image:
    t = new_canvas(16, 16)
    rect(t, 0, 0, 15, 15, base)
    # Beveled flagstones (2 staggered stones)
    split_y = 8
    split_x1 = 7 if variant % 2 == 0 else 10
    split_x2 = 12 if variant % 2 == 0 else 5
    line(t, 0, split_y, 15, split_y, crack)
    line(t, split_x1, 0, split_x1, split_y, crack)
    line(t, split_x2, split_y, split_x2, 15, crack)
    # Top/left highlights
    line(t, 0, 0, 15, 0, hi)
    line(t, 0, split_y + 1, 15, split_y + 1, hi)
    line(t, 0, 15, 15, 15, sh)
    # Subtle grain dots
    for _ in range(5):
        px(t, rng.randint(1, 14), rng.randint(1, 14), sh if rng.random() < 0.5 else hi)
    if variant == 3:
        # Subtle hairline crack
        line(t, 3, 3, 6, 5, crack)
        line(t, 6, 5, 5, 7, crack)
    if moss:
        for _ in range(3 + variant):
            mx, my = rng.randint(0, 14), rng.randint(0, 14)
            px(t, mx, my, BAMBOO)
            if rng.random() < 0.5:
                px(t, mx + 1, my, BAMBOO_HI)
    if frost:
        for _ in range(4):
            fx_, fy_ = rng.randint(1, 14), rng.randint(1, 14)
            px(t, fx_, fy_, hx("#C9ECFF"))
    return t


def make_wall_tile(top_col: RGBA, mid_col: RGBA, bot_col: RGBA, trim_col: RGBA) -> Image.Image:
    t = new_canvas(16, 16)
    rect(t, 0, 0, 15, 3, top_col)
    rect(t, 0, 4, 15, 5, trim_col)
    rect(t, 0, 6, 15, 13, mid_col)
    rect(t, 0, 14, 15, 15, bot_col)
    line(t, 0, 15, 15, 15, INK)
    for x in (3, 7, 11, 15):
        line(t, x, 6, x, 13, bot_col)
    return t


def make_taegeuk_medallion(size: int = 64) -> Image.Image:
    img = new_canvas(size, size)
    c = size / 2.0 - 0.5
    # Outer circular stone plinth & gold border
    ellipse(img, c, c, 30, 30, INK)
    ellipse(img, c, c, 28.5, 28.5, GOLD_SH)
    ellipse(img, c, c, 27, 27, GOLD)
    ellipse(img, c, c, 25, 25, WHITE)
    ellipse(img, c, c, 23.5, 23.5, WHITE_SH)
    ellipse(img, c, c, 22.5, 22.5, WHITE)

    # Classic crisp Taegeuk yin-yang swirl (red upper, blue lower)
    r = 14.0
    for y in range(size):
        for x in range(size):
            dx = x - c
            dy = y - c
            d2 = dx * dx + dy * dy
            if d2 <= r * r:
                # Slight 30-deg Korean flag tilt
                ang = math.radians(-22)
                rx = dx * math.cos(ang) - dy * math.sin(ang)
                ry = dx * math.sin(ang) + dy * math.cos(ang)
                d_left = (rx + r * 0.5) ** 2 + ry * ry
                d_right = (rx - r * 0.5) ** 2 + ry * ry
                if d_left <= (r * 0.5) ** 2:
                    px(img, x, y, RED_HI if ry < -1 else RED)
                elif d_right <= (r * 0.5) ** 2:
                    px(img, x, y, BLUE_HI if ry < 1 else BLUE)
                elif ry < 0:
                    px(img, x, y, RED if dx < 4 else RED_HI)
                else:
                    px(img, x, y, BLUE if dx > -4 else BLUE_SH)
    # 4 corner black trigrams (Geon, Ri, Gam, Gon) around the medallion!
    def draw_trigram_mini(cx_: float, cy_: float, bars: Tuple[bool, bool, bool], angle_deg: float) -> None:
        rad = math.radians(angle_deg)
        ca, sa = math.cos(rad), math.sin(rad)
        for bi, solid in enumerate(bars):
            by = (bi - 1) * 2.4
            for bx in range(-4, 5):
                if not solid and -1 <= bx <= 1:
                    continue
                ox = cx_ + bx * ca - by * sa
                oy = cy_ + bx * sa + by * ca
                px(img, round(ox), round(oy), INK)

    draw_trigram_mini(c - 15, c - 13, (True, True, True), -40)   # Geon
    draw_trigram_mini(c + 15, c - 13, (False, True, False), 40)  # Gam
    draw_trigram_mini(c - 15, c + 13, (True, False, True), 40)   # Ri
    draw_trigram_mini(c + 15, c + 13, (False, False, False), -40)  # Gon
    return img


def make_pillar_crimson() -> Image.Image:
    p = new_canvas(16, 48)
    # Dancheong jade/gold cap top
    rect(p, 1, 2, 14, 9, JADE)
    rect(p, 1, 2, 14, 3, JADE_HI)
    rect(p, 2, 5, 13, 6, GOLD)
    rect(p, 2, 7, 13, 8, RED_HI)
    # Tall crimson cylindrical column
    rect(p, 3, 9, 12, 41, RED)
    rect(p, 4, 9, 6, 41, RED_HI)
    rect(p, 10, 9, 12, 41, RED_SH)
    # Decorative gold band
    rect(p, 3, 35, 12, 36, GOLD)
    # Stone pedestal base
    rect(p, 1, 41, 14, 46, SLATE_1)
    rect(p, 1, 44, 14, 46, SLATE_3)
    return add_outline(p, INK)


def make_lantern(is_red: bool, frame: int) -> Image.Image:
    img = new_canvas(16, 32)
    glow = new_canvas(16, 32)
    body_c = RED if is_red else BLUE
    body_hi = RED_HI if is_red else BLUE_HI
    cap_c = BLUE if is_red else RED
    sway = 1 if frame == 1 else 0
    # Warm inner glow halo
    ellipse(glow, 8 + sway, 15, 7, 8, hx("#FFB347", 95) if is_red else hx("#5BB9FF", 95))
    # Hanging rope
    line(img, 8, 0, 8 + sway, 7, GOLD_SH)
    # Top wooden/gold ring
    rect(img, 5 + sway, 7, 11 + sway, 8, GOLD)
    # Cheongsachorong two-tone silk body!
    rect(img, 4 + sway, 9, 12 + sway, 13, cap_c)
    rect(img, 4 + sway, 14, 12 + sway, 21, body_c)
    rect(img, 6 + sway, 14, 9 + sway, 20, body_hi)
    rect(img, 7 + sway, 15, 8 + sway, 19, GOLD_HI if frame == 1 else hx("#FFEAA6"))
    # Silk ribs
    line(img, 4 + sway, 13, 12 + sway, 13, INK_SOFT)
    line(img, 4 + sway, 18, 12 + sway, 18, INK_SOFT)
    # Bottom ring & red/gold tassel
    rect(img, 5 + sway, 22, 11 + sway, 23, GOLD)
    line(img, 8 + sway, 24, 8 + sway, 29, RED_HI if is_red else GOLD, 2)
    return composite_above(glow, add_outline(img, INK))


def make_brazier(frame: int) -> Image.Image:
    img = new_canvas(16, 32)
    glow = new_canvas(16, 32)
    ellipse(glow, 8, 11, 7, 7, hx("#FF9922", 100))
    # Stone pedestal & iron bowl
    rect(img, 4, 24, 11, 29, SLATE_1)
    rect(img, 3, 28, 12, 30, SLATE_3)
    poly(img, [(2, 16), (13, 16), (11, 24), (4, 24)], hx("#2D3548"))
    rect(img, 2, 15, 13, 17, GOLD_SH)
    # Animated flames
    if frame == 0:
        poly(img, [(3, 15), (6, 6), (8, 10), (10, 4), (13, 15)], RED_HI)
        poly(img, [(5, 15), (8, 8), (11, 15)], ORANGE_HI)
        rect(img, 7, 12, 9, 14, WHITE_PURE)
    else:
        poly(img, [(3, 15), (5, 4), (8, 9), (11, 6), (13, 15)], RED_HI)
        poly(img, [(5, 15), (7, 7), (10, 15)], ORANGE_HI)
        rect(img, 6, 11, 8, 14, GOLD_HI)
    return composite_above(glow, add_outline(img, INK))


def make_jangseung(variant: int) -> Image.Image:
    img = new_canvas(16, 32)
    # Carved Korean village guardian totem
    stone = hx("#7E8799") if variant == 0 else hx("#8B6F50")
    sh = hx("#525A6B") if variant == 0 else hx("#5E4831")
    hi = hx("#A6B0C2") if variant == 0 else hx("#B59670")
    rect(img, 4, 8, 11, 29, stone)
    rect(img, 4, 8, 6, 29, hi)
    rect(img, 10, 8, 11, 29, sh)
    # Hat / crown
    rect(img, 2, 5, 13, 8, RED if variant == 0 else JADE)
    rect(img, 4, 3, 11, 5, GOLD_SH)
    # Expressive carved eyes & grinning mouth
    rect(img, 5, 10, 7, 12, WHITE_PURE)
    px(img, 6, 11, INK)
    rect(img, 9, 10, 11, 12, WHITE_PURE)
    px(img, 10, 11, INK)
    rect(img, 7, 13, 8, 15, sh)
    rect(img, 5, 16, 10, 18, INK)
    px(img, 6, 17, WHITE_PURE)
    px(img, 9, 17, WHITE_PURE)
    # Carved inscription dashes
    for yy in (21, 23, 25):
        rect(img, 6, yy, 9, yy, sh)
    return add_outline(img, INK)


def make_bamboo_cluster(wide: bool = True, variant: int = 0) -> Image.Image:
    w = 32 if wide else 16
    img = new_canvas(w, 48)
    stalks = [(6, 4), (13, 1), (20, 6), (26, 2)] if wide else [(7, 2)]
    for i, (sx, top) in enumerate(stalks):
        col = BAMBOO if (i + variant) % 2 == 0 else JADE
        hi = BAMBOO_HI if (i + variant) % 2 == 0 else JADE_HI
        rect(img, sx - 1, top, sx + 1, 45, col)
        px_x = sx - 1
        line(img, px_x, top, px_x, 45, hi)
        # Bamboo nodes every 7px
        for ny in range(top + 5, 44, 7):
            rect(img, sx - 2, ny, sx + 2, ny, BAMBOO_SH)
            px(img, sx - 1, ny - 1, BAMBOO_HI)
        # Crisp leaf sprays near top
        ellipse(img, sx - 3, top + 6, 3.5, 1.5, BAMBOO_HI)
        ellipse(img, sx + 4, top + 9, 3.5, 1.5, BAMBOO)
        ellipse(img, sx + 2, top + 3, 3.0, 1.5, BAMBOO_HI)
    return add_outline(img, INK)


def make_korean_gate(is_open: bool) -> Image.Image:
    img = new_canvas(48, 48)
    # Curved hanok jade/terracotta roof eave at top
    poly(img, [(1, 13), (8, 5), (39, 5), (46, 13)], SLATE_1)
    line(img, 1, 13, 46, 13, GOLD)
    rect(img, 6, 13, 41, 17, JADE)
    rect(img, 6, 14, 41, 15, RED)
    # Curved upward roof tips
    rect(img, 0, 10, 4, 13, SLATE_0)
    rect(img, 43, 10, 47, 13, SLATE_0)
    # Roof ridges
    for rx in range(8, 40, 4):
        line(img, rx, 6, rx, 12, SLATE_3)
    # Crimson main pillars
    rect(img, 6, 17, 11, 45, RED)
    rect(img, 7, 17, 8, 45, RED_HI)
    rect(img, 36, 17, 41, 45, RED)
    rect(img, 37, 17, 38, 45, RED_HI)
    # Door opening / heavy wooden doors
    if is_open:
        rect(img, 12, 17, 35, 45, hx("#0F1524"))
        ellipse(img, 24, 31, 9, 10, hx("#1D4B9E"))
        ellipse(img, 24, 31, 6, 7, CYAN)
        ellipse(img, 24, 31, 3, 4, WHITE_PURE)
    else:
        rect(img, 12, 17, 35, 45, WOOD_2)
        line(img, 23, 17, 23, 45, INK)
        line(img, 24, 17, 24, 45, INK)
        for yy in (22, 32, 41):
            rect(img, 13, yy, 34, yy + 1, WOOD_3)
        # Gold door knockers
        ellipse(img, 19, 31, 2, 2, GOLD)
        ellipse(img, 28, 31, 2, 2, GOLD)
    return add_outline(img, INK)


def make_portal_taegeuk(frame: int) -> Image.Image:
    img = new_canvas(48, 48)
    # Outer glowing arcane stone arch
    ellipse(img, 24, 24, 21, 21, SLATE_2)
    ellipse(img, 24, 24, 18.5, 18.5, GOLD if frame == 0 else GOLD_HI)
    ellipse(img, 24, 24, 16, 16, BLUE_SH)
    # Swirling vortex rings
    c = 23.5
    phase = 0.0 if frame == 0 else math.pi * 0.5
    for y in range(6, 42):
        for x in range(6, 42):
            dx, dy = x - c, y - c
            dist = math.hypot(dx, dy)
            if dist <= 15.0:
                ang = math.atan2(dy, dx) + dist * 0.25 + phase
                s = math.sin(ang * 2.0)
                if dist < 4.5:
                    px(img, x, y, WHITE_PURE)
                elif s > 0.25:
                    px(img, x, y, RED_HI if dist < 10 else RED)
                elif s < -0.25:
                    px(img, x, y, CYAN_HI if dist < 10 else BLUE_HI)
                else:
                    px(img, x, y, hx("#142654"))
    return add_outline(img, INK)


def make_dancheong_border(w: int, h: int, variant: int) -> Image.Image:
    img = new_canvas(w, h)
    if h >= 24:
        # Layered horizontal Korean dancheong roof eave cornice!
        rect(img, 0, 0, w - 1, 7, SLATE_1)
        for x in range(0, w, 4):
            line(img, x, 0, x, 7, SLATE_3)
            line(img, x + 1, 1, x + 1, 6, hx("#6B7794"))
        rect(img, 0, 8, w - 1, 10, GOLD)
        rect(img, 0, 11, w - 1, 17, JADE)
        rect(img, 0, 11, w - 1, 12, JADE_HI)
        for x in range(0, w, 8):
            c = RED if (x // 8 + variant) % 2 == 0 else BLUE
            rect(img, x + 1, 13, x + 6, 16, c)
            px(img, x + 3, 14, GOLD_HI)
            px(img, x + 4, 15, WHITE)
        rect(img, 0, 18, w - 1, 21, RED_SH if variant == 0 else BLUE_SH)
        for x in range(0, w, 4):
            rect(img, x + 1, 18, x + 2, 20, GOLD)
        rect(img, 0, 22, w - 1, h - 2, JADE_SH)
        rect(img, 0, 24, w - 1, 28, WOOD_2)
        line(img, 0, 24, w - 1, 24, WOOD_1)
        line(img, 0, 0, w - 1, 0, INK)
        line(img, 0, h - 1, w - 1, h - 1, INK)
        return img
    # Jade base beam with classic Korean lotus / red / gold / blue dancheong blocks!
    rect(img, 0, 0, w - 1, h - 1, JADE)
    rect(img, 0, 0, w - 1, 2, JADE_HI)
    rect(img, 0, h - 3, w - 1, h - 1, JADE_SH)
    for x in range(0, w, 8):
        rect(img, x + 1, 4, x + 6, h - 5, RED if (x // 8 + variant) % 2 == 0 else BLUE)
        rect(img, x + 2, 5, x + 5, h - 6, GOLD if (x // 8 + variant) % 2 == 0 else WHITE)
        px(img, x + 3, h // 2, RED if variant == 0 else BLUE)
    line(img, 0, 0, w - 1, 0, INK)
    line(img, 0, h - 1, w - 1, h - 1, INK)
    return img


def make_trigram_crest(kind: str) -> Image.Image:
    img = new_canvas(16, 16)
    colors = {
        "geon": (CYAN_HI, BLUE),
        "ri": (ORANGE_HI, RED),
        "gam": (CYAN_HI, JADE),
        "gon": (GOLD_HI, hx("#7D5224")),
    }
    fg, bg = colors[kind]
    ellipse(img, 7.5, 7.5, 6.8, 6.8, bg)
    ellipse(img, 7.5, 7.5, 5.5, 5.5, INK)
    patterns = {
        "geon": (True, True, True),
        "ri": (True, False, True),
        "gam": (False, True, False),
        "gon": (False, False, False),
    }
    for i, solid in enumerate(patterns[kind]):
        y = 4 + i * 3
        if solid:
            rect(img, 3, y, 12, y + 1, fg)
        else:
            rect(img, 3, y, 6, y + 1, fg)
            rect(img, 9, y, 12, y + 1, fg)
    return add_outline(img, INK)


def make_icon(kind: str) -> Image.Image:
    img = new_canvas(16, 16)
    if kind == "won":
        ellipse(img, 7.5, 7.5, 5.8, 5.8, GOLD)
        ellipse(img, 7.5, 7.5, 4.2, 4.2, GOLD_HI)
        rect(img, 6, 6, 9, 9, GOLD_SH)
        rect(img, 7, 7, 8, 8, TRANSP)
    elif kind == "insignia":
        # Stylized Taekwondo belt medal ribbon!
        poly(img, [(3, 2), (7, 2), (9, 8), (5, 8)], RED)
        poly(img, [(9, 2), (13, 2), (11, 8), (7, 8)], BLUE)
        ellipse(img, 8, 10, 4.5, 4.5, GOLD)
        ellipse(img, 8, 10, 2.5, 2.5, WHITE_PURE)
    elif kind == "ginseng":
        # Warm red/gold celadon tea cup with rising steam
        rect(img, 3, 8, 12, 13, JADE)
        rect(img, 4, 9, 10, 11, JADE_HI)
        rect(img, 4, 7, 11, 8, RED_HI)
        line(img, 6, 2, 6, 5, WHITE_PURE)
        line(img, 10, 1, 10, 4, WHITE_PURE)
    elif kind == "scroll":
        # Rolled Korean hanji technique scroll tied with red ribbon
        rect(img, 3, 4, 12, 11, WHITE)
        rect(img, 2, 3, 13, 4, GOLD)
        rect(img, 2, 11, 13, 12, GOLD)
        rect(img, 7, 4, 8, 11, RED)
        px(img, 5, 6, INK)
        px(img, 10, 8, INK)
    return add_outline(img, INK)


def make_projectile(kind: str) -> Image.Image:
    img = new_canvas(16, 16)
    if kind in ("ki_0", "ki_1"):
        ellipse(img, 8, 8, 5.5, 5.5, BLUE_HI if kind == "ki_0" else CYAN_HI)
        ellipse(img, 8, 7, 4.0, 3.0, RED_HI)
        ellipse(img, 8, 8, 2.5, 2.5, WHITE_PURE)
        if kind == "ki_1":
            px(img, 2, 5, GOLD_HI)
            px(img, 14, 11, CYAN_HI)
    elif kind == "arrow":
        line(img, 2, 8, 12, 8, RED_HI, 2)
        poly(img, [(10, 5), (15, 8), (10, 11)], WHITE_PURE)
        line(img, 1, 6, 4, 8, GOLD_HI)
        line(img, 1, 10, 4, 8, GOLD_HI)
    elif kind == "wave_red":
        arc_band(img, 5, 8, 5, 9, -65, 65, RED_HI)
        arc_band(img, 5, 8, 6, 8, -45, 45, GOLD_HI)
    elif kind == "wave_blue":
        arc_band(img, 5, 8, 5, 9, -65, 65, BLUE_HI)
        arc_band(img, 5, 8, 6, 8, -45, 45, CYAN_HI)
    elif kind == "spikes_off":
        rect(img, 2, 2, 13, 13, SLATE_2)
        for sx, sy in ((5, 5), (10, 5), (5, 10), (10, 10)):
            ellipse(img, sx, sy, 1.5, 1.5, INK)
    elif kind == "spikes_on":
        rect(img, 2, 2, 13, 13, SLATE_2)
        for sx, sy in ((5, 5), (10, 5), (5, 10), (10, 10)):
            poly(img, [(sx - 2, sy + 2), (sx, sy - 3), (sx + 2, sy + 2)], hx("#E4F1FF"))
            px(img, sx, sy - 2, RED_HI)
    elif kind == "petal":
        ellipse(img, 8, 8, 3.0, 2.0, hx("#FF9BB3"))
        px(img, 7, 7, hx("#FFD6E0"))
        px(img, 10, 9, hx("#E06C88"))
    return img


def make_altar_belts() -> Image.Image:
    img = new_canvas(32, 32)
    # Stone dais with glowing Taegeuk crest & folded colorful belts!
    rect(img, 3, 16, 28, 29, SLATE_1)
    rect(img, 5, 12, 26, 24, WHITE_SH)
    rect(img, 3, 26, 28, 29, SLATE_3)
    rect(img, 6, 13, 25, 15, GOLD)
    # Stack of mini belt bars representing progression
    for i, c in enumerate((WHITE, GOLD, JADE, BLUE, RED, INK)):
        rect(img, 7 + i * 3, 16, 9 + i * 3, 20, c)
    # Floating golden emblem above altar
    ellipse(img, 16, 7, 5, 5, GOLD_HI)
    ellipse(img, 16, 7, 3, 3, RED)
    return add_outline(img, INK)


def make_belt_rack() -> Image.Image:
    img = new_canvas(32, 32)
    # Wooden Dojang rack holding 6 mastery belts!
    rect(img, 3, 4, 5, 29, WOOD_2)
    rect(img, 26, 4, 28, 29, WOOD_2)
    rect(img, 2, 27, 29, 29, WOOD_3)
    colors = [WHITE, GOLD, JADE, BLUE, RED, INK]
    for i, c in enumerate(colors):
        yy = 6 + i * 3
        rect(img, 5, yy, 26, yy + 1, c)
        px(img, 15, yy + 1, GOLD if c == INK else INK_SOFT)
    return add_outline(img, INK)


def make_banner(is_red: bool) -> Image.Image:
    img = new_canvas(16, 32)
    col = RED if is_red else BLUE
    hi = RED_HI if is_red else BLUE_HI
    rect(img, 2, 2, 13, 4, GOLD)
    rect(img, 3, 5, 12, 26, col)
    rect(img, 4, 5, 5, 25, hi)
    poly(img, [(3, 26), (7, 23), (12, 26), (12, 29), (7, 26), (3, 29)], col)
    # Stylized golden calligraphy brush strokes
    rect(img, 6, 8, 9, 9, GOLD_HI)
    line(img, 7, 10, 7, 16, GOLD_HI)
    rect(img, 5, 13, 10, 14, GOLD_HI)
    rect(img, 6, 18, 9, 20, WHITE_PURE)
    return add_outline(img, INK)


def make_tea_stall() -> Image.Image:
    img = new_canvas(48, 32)
    # Striped Hanok tea merchant canopy
    for x in range(2, 46, 6):
        rect(img, x, 3, x + 5, 11, RED if (x // 6) % 2 == 0 else WHITE)
    line(img, 2, 11, 45, 11, GOLD)
    # Wooden counter posts & counter
    rect(img, 4, 12, 6, 29, WOOD_3)
    rect(img, 41, 12, 43, 29, WOOD_3)
    rect(img, 4, 18, 43, 29, WOOD_0)
    rect(img, 4, 18, 43, 20, WOOD_1)
    rect(img, 4, 26, 43, 29, WOOD_3)
    # Teapot & celadon cups on counter
    ellipse(img, 14, 15, 3.5, 2.5, JADE)
    px(img, 18, 14, JADE_HI)
    rect(img, 24, 15, 27, 17, JADE_HI)
    rect(img, 30, 15, 33, 17, JADE_HI)
    # Friendly hanging lantern
    rect(img, 37, 12, 40, 16, RED_HI)
    return add_outline(img, INK)


def make_records_board() -> Image.Image:
    img = new_canvas(32, 32)
    rect(img, 5, 24, 8, 29, WOOD_3)
    rect(img, 23, 24, 26, 29, WOOD_3)
    rect(img, 3, 4, 28, 24, WOOD_2)
    rect(img, 5, 6, 26, 22, WHITE)
    rect(img, 2, 2, 29, 5, JADE)
    # Hanging scroll entries
    for yy in (9, 13, 17):
        rect(img, 8, yy, 23, yy + 1, INK_SOFT)
        px(img, 8, yy, RED)
    return add_outline(img, INK)


def make_shrine_stone() -> Image.Image:
    img = new_canvas(32, 32)
    rect(img, 4, 24, 27, 29, SLATE_3)
    rect(img, 7, 10, 24, 24, SLATE_1)
    rect(img, 5, 6, 26, 10, SLATE_0)
    rect(img, 9, 12, 22, 22, SLATE_2)
    ellipse(img, 15.5, 17, 4, 4, GOLD)
    ellipse(img, 15.5, 17, 2, 2, CYAN_HI)
    return add_outline(img, INK)


def make_roof_tile(corner: bool) -> Image.Image:
    img = new_canvas(32, 16)
    rect(img, 0, 2, 31, 14, SLATE_1)
    rect(img, 0, 0, 31, 3, SLATE_0)
    for x in range(0, 32, 4):
        line(img, x, 2, x, 13, SLATE_3)
        line(img, x + 1, 3, x + 1, 12, hx("#6B7794"))
    rect(img, 0, 12, 31, 15, JADE if not corner else RED)
    line(img, 0, 15, 31, 15, GOLD)
    return img


def generate_tiles_and_props() -> Dict:
    rng = random.Random(2026)
    sheet = new_canvas(256, 256)
    rects: Dict[str, Dict] = {}

    def place(name: str, img: Image.Image, x: int, y: int, category: str) -> None:
        w, h = img.size
        assert 0 <= x and 0 <= y and x + w <= sheet.width and y + h <= sheet.height, f"{name} out of bounds"
        for existing_name, existing in rects.items():
            ex, ey, ew, eh = existing["x"], existing["y"], existing["w"], existing["h"]
            overlap = not (x + w <= ex or ex + ew <= x or y + h <= ey or ey + eh <= y)
            assert not overlap, f"{name} ({x},{y},{w},{h}) overlaps {existing_name} ({ex},{ey},{ew},{eh})"
        sheet.alpha_composite(img, (x, y))
        rects[name] = {"x": x, "y": y, "w": w, "h": h, "category": category}

    # Row 0 (y=0): Dojang wood floor & wall
    for i in range(4):
        place(f"dojang_wood_{i}", make_wood_tile(i, rng), i * 16, 0, "tile")
    place("dojang_wall_0", make_wall_tile(JADE, WHITE_SH, WOOD_2, GOLD), 64, 0, "tile")
    place("dojang_wall_1", make_wall_tile(JADE_SH, WHITE_DP, WOOD_3, GOLD_SH), 80, 0, "tile")
    place("dojang_trim_0", make_dancheong_border(16, 16, 0), 96, 0, "tile")
    place("dojang_trim_1", make_dancheong_border(16, 16, 1), 112, 0, "tile")

    # Row 1 (y=16): Hanok terracotta stone floor & wall
    for i in range(4):
        place(f"hanok_terracotta_{i}", make_stone_tile(TERRA_0, TERRA_1, TERRA_2, TERRA_3, i, rng), i * 16, 16, "tile")
    place("hanok_wall_0", make_wall_tile(SLATE_1, hx("#DFD4BE"), TERRA_2, RED), 64, 16, "tile")
    place("hanok_wall_1", make_wall_tile(SLATE_2, hx("#C2B59D"), TERRA_3, RED_SH), 80, 16, "tile")
    place("hanok_edge_0", make_stone_tile(SLATE_1, SLATE_0, SLATE_2, INK, 0, rng), 96, 16, "tile")
    place("hanok_edge_1", make_stone_tile(SLATE_1, SLATE_0, SLATE_2, INK, 1, rng), 112, 16, "tile")

    # Row 2 (y=32): Bamboo mossy stone floor & wall
    for i in range(4):
        place(f"bamboo_moss_{i}", make_stone_tile(MOSS_0, MOSS_1, MOSS_2, MOSS_3, i, rng, moss=True), i * 16, 32, "tile")
    place("bamboo_wall_0", make_wall_tile(BAMBOO, BAMBOO_SH, MOSS_3, GOLD_SH), 64, 32, "tile")
    place("bamboo_wall_1", make_wall_tile(JADE, JADE_SH, MOSS_3, JADE_HI), 80, 32, "tile")
    place("bamboo_dirt_0", make_stone_tile(hx("#755E47"), hx("#8C7257"), hx("#594634"), hx("#3D2F23"), 0, rng), 96, 32, "tile")
    place("bamboo_dirt_1", make_stone_tile(hx("#755E47"), hx("#8C7257"), hx("#594634"), hx("#3D2F23"), 2, rng), 112, 32, "tile")

    # Row 3 (y=48): Mountain dark slate floor & wall
    for i in range(4):
        place(f"mountain_slate_{i}", make_stone_tile(SLATE_0, SLATE_1, SLATE_2, SLATE_3, i, rng, frost=(i == 3)), i * 16, 48, "tile")
    place("mountain_wall_0", make_wall_tile(SLATE_1, SLATE_2, SLATE_3, RED), 64, 48, "tile")
    place("mountain_wall_1", make_wall_tile(SLATE_1, SLATE_2, SLATE_3, BLUE), 80, 48, "tile")
    place("mountain_frost_0", make_stone_tile(SLATE_1, hx("#B6DDF7"), SLATE_2, SLATE_3, 1, rng, frost=True), 96, 48, "tile")
    place("mountain_frost_1", make_stone_tile(SLATE_0, hx("#B6DDF7"), SLATE_2, SLATE_3, 2, rng, frost=True), 112, 48, "tile")

    # Top-right compact icons, trigrams, projectiles, roof borders (x=128..255, y=0..63)
    for i, t_name in enumerate(("geon", "ri", "gam", "gon")):
        place(f"trigram_{t_name}", make_trigram_crest(t_name), 128 + i * 16, 0, "crest")
    for i, ic in enumerate(("won", "insignia", "ginseng", "scroll")):
        place(f"icon_{ic}", make_icon(ic), 192 + i * 16, 0, "icon")

    for i, pr in enumerate(("ki_0", "ki_1", "arrow", "wave_red", "wave_blue", "spikes_off", "spikes_on", "petal")):
        place(f"proj_{pr}", make_projectile(pr), 128 + i * 16, 16, "projectile")

    place("dancheong_border_h0", make_dancheong_border(32, 16, 0), 128, 32, "prop")
    place("dancheong_border_h1", make_dancheong_border(32, 16, 1), 160, 32, "prop")
    place("hanok_roof_tile", make_roof_tile(False), 192, 32, "prop")
    place("hanok_roof_corner", make_roof_tile(True), 224, 32, "prop")

    # Props Band A (y=64..127)
    place("taegeuk_medallion", make_taegeuk_medallion(64), 0, 64, "prop")
    place("pillar_crimson", make_pillar_crimson(), 64, 64, "prop")
    place("lantern_red_0", make_lantern(True, 0), 80, 64, "prop")
    place("lantern_red_1", make_lantern(True, 1), 96, 64, "prop")
    place("lantern_blue_0", make_lantern(False, 0), 112, 64, "prop")
    place("lantern_blue_1", make_lantern(False, 1), 128, 64, "prop")
    place("brazier_0", make_brazier(0), 144, 64, "prop")
    place("brazier_1", make_brazier(1), 160, 64, "prop")
    place("jangseung_0", make_jangseung(0), 176, 64, "prop")
    place("jangseung_1", make_jangseung(1), 192, 64, "prop")
    place("bamboo_cluster_0", make_bamboo_cluster(wide=True, variant=0), 208, 64, "prop")
    place("bamboo_stalk", make_bamboo_cluster(wide=False, variant=1), 240, 64, "prop")

    # Props Band B (y=128..191)
    place("korean_gate_closed", make_korean_gate(False), 0, 128, "prop")
    place("korean_gate_open", make_korean_gate(True), 48, 128, "prop")
    place("portal_taegeuk_0", make_portal_taegeuk(0), 96, 128, "prop")
    place("portal_taegeuk_1", make_portal_taegeuk(1), 144, 128, "prop")
    place("altar_belts", make_altar_belts(), 192, 128, "prop")
    place("belt_rack", make_belt_rack(), 224, 128, "prop")

    # Props Band C (y=192..255)
    place("dancheong_eave_0", make_dancheong_border(32, 32, 0), 0, 192, "prop")
    place("dancheong_eave_1", make_dancheong_border(32, 32, 1), 32, 192, "prop")
    place("calligraphy_banner_red", make_banner(True), 64, 192, "prop")
    place("calligraphy_banner_blue", make_banner(False), 80, 192, "prop")
    place("tea_stall", make_tea_stall(), 96, 192, "prop")
    place("records_board", make_records_board(), 144, 192, "prop")
    place("shrine_stone", make_shrine_stone(), 176, 192, "prop")
    place("bamboo_cluster_1", make_bamboo_cluster(wide=True, variant=1), 208, 192, "prop")

    sheet.save(IMG_DIR / "tiles_and_props.png")
    return {
        "tiles_and_props": {
            "file": "tiles_and_props.png",
            "width": sheet.width,
            "height": sheet.height,
            "tileSize": 16,
            "regions": rects,
        }
    }


# ---------------------------------------------------------------------------
# Android Taegeuk Launcher Icons (mipmap-mdpi .. mipmap-xxxhdpi)
# ---------------------------------------------------------------------------

def generate_android_icons() -> None:
    # Draw crisp native 48x48 pixel-art Taegeuk badge (no jagged downscaling!)
    master = new_canvas(48, 48)
    c = 23.5
    ellipse(master, c, c, 22.5, 22.5, INK)
    ellipse(master, c, c, 20.5, 20.5, GOLD_SH)
    ellipse(master, c, c, 19.0, 19.0, GOLD)
    ellipse(master, c, c, 17.0, 17.0, WHITE)

    # Crisp native Taegeuk swirl
    r = 10.5
    ang = math.radians(-22)
    ca, sa = math.cos(ang), math.sin(ang)
    for y in range(48):
        for x in range(48):
            dx, dy = x - c, y - c
            if dx * dx + dy * dy <= r * r:
                rx = dx * ca - dy * sa
                ry = dx * sa + dy * ca
                if (rx + r * 0.5) ** 2 + ry * ry <= (r * 0.5) ** 2:
                    px(master, x, y, RED_HI if ry < -1 else RED)
                elif (rx - r * 0.5) ** 2 + ry * ry <= (r * 0.5) ** 2:
                    px(master, x, y, BLUE_HI if ry < 1 else BLUE)
                elif ry < 0:
                    px(master, x, y, RED if dx < 3 else RED_HI)
                else:
                    px(master, x, y, BLUE if dx > -3 else BLUE_SH)

    # Clean dark outer rim around the Taegeuk badge
    for bx, by in ((11, 13), (36, 13), (11, 34), (36, 34)):
        px(master, bx, by, INK)
    # Minimalist crisp 2-bar Korean corner accents (readable even at 48dp!)
    for sy in (-1, 1):
        for sx in (-1, 1):
            px(master, round(c + sx * 12), round(c + sy * 10), INK)
            px(master, round(c + sx * 11), round(c + sy * 11), INK)
            px(master, round(c + sx * 10), round(c + sy * 12), INK)

    # Gold rim specular glint
    px(master, 11, 9, GOLD_HI)
    px(master, 12, 8, WHITE_PURE)
    px(master, 10, 10, GOLD_HI)

    sizes = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    for folder, sz in sizes.items():
        target_dir = RES_DIR / folder
        target_dir.mkdir(parents=True, exist_ok=True)
        resized = master.resize((sz, sz), Image.Resampling.NEAREST)
        resized.save(target_dir / "ic_launcher.png")


# ---------------------------------------------------------------------------
# Retro 16-bit 22050Hz Mono WAV Synthesizer
# ---------------------------------------------------------------------------

SR = 22050


def _write_wav(path: Path, samples: Sequence[float], normalize: float = 0.88, tail_fade: int = 88) -> None:
    if not samples:
        return
    # Remove any DC bias so waveforms stay symmetrically centered around 0
    mean_dc = sum(samples) / len(samples)
    centered = [s - mean_dc for s in samples]
    # Short linear fade-out on SFX tails to eliminate end-of-clip clicks
    if tail_fade > 0 and len(centered) > tail_fade * 2:
        for i in range(tail_fade):
            w = 1.0 - (i / tail_fade)
            centered[-tail_fade + i] *= w
        centered[-1] = 0.0
    peak = max((abs(s) for s in centered), default=1e-6)
    gain = normalize / peak if peak > 1e-6 else 1.0
    data = bytearray()
    for s in centered:
        v = max(-1.0, min(1.0, s * gain))
        data.extend(struct.pack("<h", int(v * 32767)))
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(bytes(data))


def _pulse(phase: float, duty: float = 0.5) -> float:
    # DC-balanced pulse wave (mean == 0 for every duty cycle)
    return 2.0 * ((1.0 if (phase % 1.0) < duty else 0.0) - duty)


def _tri(phase: float) -> float:
    f = phase % 1.0
    return 4.0 * f - 1.0 if f < 0.5 else 3.0 - 4.0 * f


def _soft_clip(x: float) -> float:
    return math.tanh(x * 1.4)


def _sfx_kick(heavy: bool = False) -> List[float]:
    rng = random.Random(101 if heavy else 102)
    dur = 0.24 if heavy else 0.13
    n = int(SR * dur)
    out: List[float] = []
    phase = 0.0
    lp = 0.0
    for i in range(n):
        t = i / SR
        u = i / n
        f0 = 220.0 if heavy else 290.0
        f1 = 42.0 if heavy else 70.0
        freq = f1 + (f0 - f1) * math.exp(-t * (22.0 if heavy else 32.0))
        phase += freq / SR
        thump = _tri(phase) * math.exp(-t * (14.0 if heavy else 22.0))
        nz = rng.uniform(-1.0, 1.0)
        cutoff = 0.28 + 0.55 * math.exp(-t * 25.0)
        lp += cutoff * (nz - lp)
        whoosh = lp * math.exp(-t * (18.0 if heavy else 28.0)) * (0.9 if heavy else 0.65)
        snap = _pulse(phase * 1.5, 0.25) * math.exp(-t * 70.0) * (0.45 if heavy else 0.30)
        out.append(_soft_clip((thump * 0.9 + whoosh + snap) * (1.0 - u * u)))
    return out


def _sfx_special_tornado() -> List[float]:
    rng = random.Random(103)
    dur = 0.48
    n = int(SR * dur)
    out: List[float] = []
    ph = 0.0
    lp = 0.0
    for i in range(n):
        t = i / SR
        u = i / n
        spin = 0.5 + 0.5 * math.sin(2 * math.pi * 6.5 * t)
        nz = rng.uniform(-1.0, 1.0)
        lp += (0.08 + 0.38 * spin) * (nz - lp)
        f = 180.0 + 360.0 * u + 80.0 * spin
        ph += f / SR
        whirl = _pulse(ph, 0.25) * 0.35 * (0.3 + 0.7 * spin)
        env = math.sin(math.pi * min(1.0, u / 0.12)) if u < 0.12 else math.exp(-(u - 0.12) * 2.2)
        out.append(_soft_clip((lp * 0.95 + whirl) * env))
    return out


def _sfx_ki_cast() -> List[float]:
    rng = random.Random(104)
    dur = 0.32
    n = int(SR * dur)
    out: List[float] = []
    p1 = p2 = p3 = 0.0
    lp = 0.0
    for i in range(n):
        t = i / SR
        u = i / n
        f_zip = 260.0 + 680.0 * (1.0 - math.exp(-t * 16.0))
        p1 += f_zip / SR
        p2 += 392.0 / SR  # G4
        p3 += 587.33 / SR  # D5
        nz = rng.uniform(-1.0, 1.0)
        lp += 0.22 * (nz - lp)
        env = min(1.0, t / 0.02) * math.exp(-t * 7.5)
        sig = _pulse(p1, 0.25) * 0.35 + _tri(p2) * 0.45 + _pulse(p3, 0.5) * 0.22 + lp * 0.30
        out.append(_soft_clip(sig * env))
    return out


def _sfx_dash() -> List[float]:
    rng = random.Random(105)
    dur = 0.16
    n = int(SR * dur)
    out: List[float] = []
    lp = 0.0
    hp_prev = 0.0
    ph = 0.0
    for i in range(n):
        t = i / SR
        u = i / n
        nz = rng.uniform(-1.0, 1.0)
        lp += (0.55 - 0.42 * u) * (nz - lp)
        hp = lp - hp_prev * 0.72
        hp_prev = lp
        ph += (180.0 - 95.0 * u) / SR
        step = _tri(ph) * math.exp(-t * 38.0) * 0.45
        env = math.sin(math.pi * u) ** 0.75
        out.append(_soft_clip(hp * 1.15 * env + step))
    return out


def _sfx_perfect_dodge() -> List[float]:
    # Sparkling Korean Pyeongjo pentatonic chime arpeggio: C6 - D6 - G6 - C7
    notes = [1046.5, 1174.66, 1567.98, 2093.0]
    dur = 0.46
    n = int(SR * dur)
    out = [0.0] * n
    for idx, freq in enumerate(notes):
        start = int(idx * 0.042 * SR)
        for i in range(start, n):
            lt = (i - start) / SR
            env = math.exp(-lt * 8.5)
            bell = math.sin(2 * math.pi * freq * lt) * 0.55 + _pulse(freq * lt, 0.125) * 0.20 + math.sin(2 * math.pi * freq * 2.756 * lt) * 0.18
            out[i] += bell * env * 0.45
    # Crisp bass glint
    ph = 0.0
    for i in range(n):
        t = i / SR
        ph += 196.0 / SR
        out[i] = _soft_clip(out[i] + _tri(ph) * math.exp(-t * 14.0) * 0.28)
    return out


def _sfx_wall_slam() -> List[float]:
    rng = random.Random(107)
    dur = 0.28
    n = int(SR * dur)
    out: List[float] = []
    ph = 0.0
    lp = 0.0
    for i in range(n):
        t = i / SR
        freq = 32.0 + 135.0 * math.exp(-t * 20.0)
        ph += freq / SR
        sub = math.sin(2 * math.pi * ph) * math.exp(-t * 10.5)
        nz = rng.uniform(-1.0, 1.0)
        lp += 0.35 * (nz - lp)
        crunch = lp * math.exp(-t * 18.0) * 1.1
        ring = _pulse(140.0 * t, 0.5) * math.exp(-t * 28.0) * 0.25
        out.append(_soft_clip(sub * 0.95 + crunch + ring))
    return out


def _sfx_hit_player() -> List[float]:
    rng = random.Random(108)
    dur = 0.20
    n = int(SR * dur)
    out: List[float] = []
    ph = 0.0
    for i in range(n):
        t = i / SR
        u = i / n
        f = 260.0 - 185.0 * u
        ph += f / SR
        buzz = _pulse(ph, 0.35) * math.exp(-t * 11.0) * 0.65
        nz = rng.uniform(-1.0, 1.0) * math.exp(-t * 32.0) * 0.55
        out.append(_soft_clip(buzz + nz))
    return out


def _sfx_enemy_die() -> List[float]:
    rng = random.Random(109)
    dur = 0.26
    n = int(SR * dur)
    notes = [659.25, 523.25, 392.0, 261.63]
    out: List[float] = []
    ph = 0.0
    lp = 0.0
    for i in range(n):
        t = i / SR
        u = i / n
        f = notes[min(len(notes) - 1, int(u * len(notes)))]
        ph += f / SR
        nz = rng.uniform(-1.0, 1.0)
        lp += 0.25 * (nz - lp)
        env = math.exp(-t * 8.5)
        out.append(_soft_clip((_pulse(ph, 0.25) * 0.45 + lp * 0.65) * env))
    return out


def _sfx_room_clear() -> List[float]:
    # Resonant Korean gong + Pyeongjo pentatonic victory motif (G4 A4 C5 D5 G5)
    dur = 1.25
    n = int(SR * dur)
    out = [0.0] * n
    # Deep brass jing/gong partials
    partials = [(98.0, 0.55, 2.0), (146.8, 0.35, 2.4), (218.0, 0.22, 3.1), (311.0, 0.14, 4.2)]
    for i in range(n):
        t = i / SR
        swell = min(1.0, t / 0.04)
        g = sum(amp * math.sin(2 * math.pi * fr * t) * math.exp(-t * dec) for fr, amp, dec in partials)
        out[i] += g * swell * 0.55

    motif = [(392.0, 0.0), (440.0, 0.11), (523.25, 0.22), (587.33, 0.33), (783.99, 0.46)]
    for freq, offset in motif:
        start = int(offset * SR)
        for i in range(start, n):
            lt = (i - start) / SR
            env = min(1.0, lt / 0.01) * math.exp(-lt * 4.2)
            out[i] += (_pulse(freq * lt, 0.25) * 0.26 + _tri(freq * lt) * 0.35) * env
    return [_soft_clip(x) for x in out]


def _sfx_boon_pick() -> List[float]:
    dur = 0.42
    n = int(SR * dur)
    out = [0.0] * n
    notes = [587.33, 783.99, 880.0, 1174.66]  # D5 G5 A5 D6
    for idx, freq in enumerate(notes):
        start = int(idx * 0.055 * SR)
        for i in range(start, n):
            lt = (i - start) / SR
            env = min(1.0, lt / 0.008) * math.exp(-lt * 7.2)
            out[i] += (math.sin(2 * math.pi * freq * lt) * 0.45 + _pulse(freq * lt, 0.25) * 0.20) * env
    return [_soft_clip(x) for x in out]


def _sfx_boss_phase() -> List[float]:
    # Double Korean war drum (buk) + dramatic spirit roar + power chord swell
    rng = random.Random(112)
    dur = 0.95
    n = int(SR * dur)
    out = [0.0] * n
    # War drums at t=0.0 and t=0.18
    for hit in (0.0, 0.18):
        start = int(hit * SR)
        ph = 0.0
        for i in range(start, min(n, start + int(0.32 * SR))):
            lt = (i - start) / SR
            ph += (52.0 + 120.0 * math.exp(-lt * 18.0)) / SR
            out[i] += _tri(ph) * math.exp(-lt * 8.5) * 0.85
    # Rising aura chord (D3 + A3 + D4 + F4)
    lp = 0.0
    for i in range(int(0.24 * SR), n):
        lt = (i - int(0.24 * SR)) / SR
        u = lt / 0.71
        nz = rng.uniform(-1.0, 1.0)
        lp += (0.08 + 0.25 * u) * (nz - lp)
        env = min(1.0, lt / 0.12) * (1.0 - max(0.0, u - 0.55) / 0.45)
        chord = (
            _pulse(146.83 * lt, 0.5) * 0.22
            + _pulse(220.0 * lt, 0.25) * 0.20
            + _pulse(293.66 * lt, 0.25) * 0.18
            + lp * 0.45
        )
        out[i] += chord * env
    return [_soft_clip(x) for x in out]


def _bgm_korea() -> List[float]:
    """Loopable 8-bar Korean Pyeongjo pentatonic chiptune at 135 BPM (G A C D E)."""
    bpm = 135.0
    step_s = (60.0 / bpm) / 2.0  # 8th-note grid
    total_steps = 64  # 8 bars * 8 eighth-notes
    n = int(round(total_steps * step_s * SR))
    out = [0.0] * n
    rng = random.Random(2026)

    # MIDI-ish frequency helper
    note_hz = {
        "G2": 98.00, "A2": 110.00, "C3": 130.81, "D3": 146.83, "E3": 164.81,
        "G3": 196.00, "A3": 220.00, "C4": 261.63, "D4": 293.66, "E4": 329.63,
        "G4": 392.00, "A4": 440.00, "C5": 523.25, "D5": 587.33, "E5": 659.25,
        "G5": 783.99, "A5": 880.00,
    }

    # Heroic Gayageum-inspired lead melody (step, note, duration in 8ths)
    melody = [
        # Bar 1-2
        (0, "G4", 2), (2, "A4", 1), (3, "C5", 1), (4, "D5", 2), (6, "E5", 2),
        (8, "G5", 3), (11, "E5", 1), (12, "D5", 2), (14, "C5", 2),
        # Bar 3-4
        (16, "A4", 2), (18, "C5", 1), (19, "D5", 1), (20, "E5", 2), (22, "D5", 1), (23, "C5", 1),
        (24, "A4", 2), (26, "G4", 2), (28, "D5", 3), (31, "C5", 1),
        # Bar 5-6 (higher energetic lift)
        (32, "G5", 2), (34, "E5", 1), (35, "D5", 1), (36, "E5", 2), (38, "G5", 2),
        (40, "A5", 2), (42, "G5", 2), (44, "E5", 2), (46, "D5", 2),
        # Bar 7-8 (strong resolution back into loop!)
        (48, "C5", 2), (50, "D5", 1), (51, "E5", 1), (52, "G5", 2), (54, "E5", 2),
        (56, "D5", 2), (58, "C5", 1), (59, "A4", 1), (60, "G4", 4),
    ]

    # Bassline groove (root per half-bar)
    bass_prog = [
        "G2", "G2", "C3", "D3",
        "E3", "D3", "C3", "D3",
        "G2", "E3", "C3", "D3",
        "A2", "C3", "D3", "G2",
    ]

    # Add Gayageum plucked square lead
    for st, nt, dur_steps in melody:
        freq = note_hz[nt]
        start = int(st * step_s * SR)
        length = int(dur_steps * step_s * SR)
        ph = 0.0
        for j in range(length):
            idx = (start + j) % n
            lt = j / SR
            vib = 1.0 + (0.008 * math.sin(2 * math.pi * 6.0 * lt) if lt > 0.14 else 0.0)
            ph += (freq * vib) / SR
            env = min(1.0, lt / 0.007) * math.exp(-lt * 3.8)
            out[idx] += _pulse(ph, 0.25) * 0.24 * env

    # Arpeggio sparkle layer (12.5% thin pulse)
    arp_notes = ["D4", "G4", "A4", "C5", "D5", "C5", "A4", "G4"]
    for st in range(total_steps):
        if st % 2 == 1:
            freq = note_hz[arp_notes[(st // 2) % len(arp_notes)]]
            start = int(st * step_s * SR)
            length = int(step_s * 0.85 * SR)
            ph = 0.0
            for j in range(length):
                idx = (start + j) % n
                lt = j / SR
                ph += freq / SR
                env = min(1.0, lt / 0.004) * math.exp(-lt * 10.5)
                out[idx] += _pulse(ph, 0.125) * 0.10 * env

    # Triangle bassline
    for bi, nt in enumerate(bass_prog):
        freq = note_hz[nt]
        for sub in (0, 2):  # Punchy eighth-note groove
            start = int((bi * 4 + sub) * step_s * SR)
            length = int(1.6 * step_s * SR)
            ph = 0.0
            for j in range(length):
                idx = (start + j) % n
                lt = j / SR
                ph += freq / SR
                env = min(1.0, lt / 0.005) * math.exp(-lt * 5.0)
                out[idx] += _tri(ph) * 0.34 * env

    # Traditional Janggu/Buk drum groove
    for st in range(total_steps):
        beat = st % 8
        start = int(st * step_s * SR)
        # Deep buk hit on 1 and 4 (and syncopated 7)
        if beat in (0, 3, 6):
            ph = 0.0
            amp = 0.34 if beat == 0 else 0.24
            for j in range(int(0.14 * SR)):
                idx = (start + j) % n
                lt = j / SR
                ph += (58.0 + 110.0 * math.exp(-lt * 24.0)) / SR
                out[idx] += _tri(ph) * math.exp(-lt * 15.0) * amp * min(1.0, lt / 0.002)
        # Crisp yeolchae bamboo stick click on 2, 4, 7
        if beat in (2, 4, 7):
            for j in range(int(0.05 * SR)):
                idx = (start + j) % n
                lt = j / SR
                nz = rng.uniform(-1.0, 1.0)
                out[idx] += (nz * 0.18 + _pulse(1400.0 * lt, 0.5) * 0.07) * math.exp(-lt * 55.0)

    # Light saturation; envelopes already wrap cleanly via (start + j) % n
    return [_soft_clip(x) for x in out]


def generate_audio() -> None:
    AUDIO_DIR.mkdir(parents=True, exist_ok=True)
    _write_wav(AUDIO_DIR / "kick_light.wav", _sfx_kick(heavy=False))
    _write_wav(AUDIO_DIR / "kick_heavy.wav", _sfx_kick(heavy=True))
    _write_wav(AUDIO_DIR / "special_tornado.wav", _sfx_special_tornado())
    _write_wav(AUDIO_DIR / "ki_cast.wav", _sfx_ki_cast())
    _write_wav(AUDIO_DIR / "dash.wav", _sfx_dash())
    _write_wav(AUDIO_DIR / "perfect_dodge.wav", _sfx_perfect_dodge())
    _write_wav(AUDIO_DIR / "wall_slam.wav", _sfx_wall_slam())
    _write_wav(AUDIO_DIR / "hit_player.wav", _sfx_hit_player())
    _write_wav(AUDIO_DIR / "enemy_die.wav", _sfx_enemy_die())
    _write_wav(AUDIO_DIR / "room_clear.wav", _sfx_room_clear())
    _write_wav(AUDIO_DIR / "boon_pick.wav", _sfx_boon_pick())
    _write_wav(AUDIO_DIR / "boss_phase.wav", _sfx_boss_phase())
    _write_wav(AUDIO_DIR / "bgm_korea.wav", _bgm_korea(), normalize=0.72, tail_fade=0)


def main() -> None:
    IMG_DIR.mkdir(parents=True, exist_ok=True)
    AUDIO_DIR.mkdir(parents=True, exist_ok=True)

    manifest: Dict = {
        "palette": {
            "dobokWhite": "#F7F5EE",
            "taegeukRed": "#CD2E3A",
            "taegeukBlue": "#0047A0",
            "inkBlack": "#141824",
            "imperialGold": "#F2B705",
            "dancheongJade": "#1E8A6E",
        },
        "version": 1,
    }
    manifest.update(generate_hero_sheets())
    manifest.update(generate_enemies_sheet())
    manifest.update(generate_tiles_and_props())

    manifest_path = IMG_DIR / "atlas_manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")

    generate_android_icons()
    generate_audio()
    print(f"Generated assets successfully in {IMG_DIR}, {AUDIO_DIR}, and Android mipmap dirs.")


if __name__ == "__main__":
    main()
