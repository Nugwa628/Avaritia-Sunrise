#!/usr/bin/env python3
"""Writes icon.png: Avaritia's own Infinity Catalyst texture (orig/, MIT), one animation frame, scaled up 16x with
nearest-neighbour to 256x256 over a dark backdrop. No Minecraft texture is used.
`--check` verifies icon.png is what this script would write."""
import io, sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "orig/avaritia/textures/items/resource_infinity_catalyst.png"
FRAME = 4  # a mid-strip frame of the 9-frame vertical animation (16x16 each)


def render() -> bytes:
    strip = Image.open(SRC).convert("RGBA")
    frame = strip.crop((0, FRAME * 16, 16, FRAME * 16 + 16))
    sprite = frame.resize((256, 256), Image.NEAREST)
    icon = Image.new("RGBA", (256, 256), (20, 16, 32, 255))  # flat backdrop: the sprite is pale
    icon.alpha_composite(sprite)
    out = io.BytesIO()
    icon.save(out, "PNG", optimize=True)
    return out.getvalue()


if __name__ == "__main__":
    data = render()
    target = ROOT / "icon.png"
    if "--check" in sys.argv:
        ok = target.exists() and target.read_bytes() == data
        print("icon.png up to date" if ok else "icon.png differs: run tools/make_icon.py")
        sys.exit(0 if ok else 1)
    target.write_bytes(data)
    print(f"wrote {target} ({len(data)} bytes)")
