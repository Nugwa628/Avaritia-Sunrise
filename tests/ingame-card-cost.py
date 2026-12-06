#!/usr/bin/env python3
"""Read the cost under the arrow of the first Neutronium Compressor card on a JEI recipe screen.

    ingame-card-cost.py SCREENSHOT GUI_W GUI_H [FONT_PNG]

Prints the text read (for example `x400`), or `?` with a reason on stderr when it cannot read it. The card's place is
the built-in JEI's RecipeGuiLayout::compute for an 82 x 36 card (as tests/ingame-jei.sh's card_at), the text's place
src/panel.rs's (COMPRESSOR_COST_Y 26, centred under the arrow, colour 0xAAAAAA). The screenshot is sampled once per
GUI pixel, so it reads the same at any window or offscreen size, and each character is matched against the vanilla
font's glyph (assets/minecraft/textures/font/ascii.png of the prepared resources).
"""
import os
import sys

from PIL import Image

CARD_W, CARD_H, COST_Y = 82, 36, 26
CHARS = "x0123456789"


def card_at(w, h, gw, gh):
    panel_w = max(w + 24, 176)
    max_panel_h = max(gh - 48, 120)
    avail = max(max_panel_h - (24 + 22 + 12), h)
    stride = h + 8
    per_page = min(max(avail // stride, 1), 4)
    panel_h = 24 + 22 + per_page * stride + 8
    px, py = (gw - panel_w) // 2, (gh - panel_h) // 2
    return px + (panel_w - w) // 2, py + 24 + 4


def glyphs(font):
    """Each character's 8-row bitmap as a list of columns (bit y set when row y is drawn), trimmed to its width."""
    im = Image.open(font).convert("RGBA")
    cell = im.width // 16
    out = {}
    for ch in CHARS:
        x0, y0 = (ord(ch) % 16) * cell, (ord(ch) // 16) * cell
        cols = [sum(1 << y for y in range(8) if im.getpixel((x0 + x * cell // 8, y0 + y * cell // 8))[3] > 128)
                for x in range(8)]
        while cols and cols[-1] == 0:
            cols.pop()
        out[ch] = cols
    return out


def read(shot, gw, gh, font):
    im = Image.open(shot).convert("RGB")
    s = im.width / gw
    cx, cy = card_at(CARD_W, CARD_H, gw, gh)

    def on(x, y):
        X, Y = int((x + 0.5) * s), int((y + 0.5) * s)
        if not (0 <= X < im.width and 0 <= Y < im.height):
            return False
        p = im.getpixel((X, Y))
        return all(abs(c - 170) <= 24 for c in p) and max(p) - min(p) <= 12

    g = glyphs(font)
    best = ""
    for dy in (0, -1, 1, -2, 2):  # the row the text starts on, in case of a one-pixel shift
        top = cy + COST_Y + dy
        cols = [sum(1 << y for y in range(8) if on(x, top + y)) for x in range(cx - 8, cx + CARD_W + 8)]
        text, i = "", 0
        while i < len(cols):
            if cols[i] == 0:
                i += 1
                continue
            m = next((ch for ch in CHARS if cols[i:i + len(g[ch])] == g[ch]
                      and (i + len(g[ch]) >= len(cols) or cols[i + len(g[ch])] == 0)), None)
            if m is None:
                text += "?"
                i += 1
                continue
            text += m
            i += len(g[m])
        if text and "?" not in text:
            return text
        best = best or text
    print(f"unreadable (best try {best!r}, card at GUI {cx},{cy}, scale {s:.2f})", file=sys.stderr)
    return "?"


if __name__ == "__main__":
    font = sys.argv[4] if len(sys.argv) > 4 else os.path.join(
        os.path.expanduser("~/.local/share/sunrise-dev/814d486/sunrise-linux-x86_64/.local/sunrise-client/26.3"),
        "assets/minecraft/textures/font/ascii.png")
    print(read(sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), font))
