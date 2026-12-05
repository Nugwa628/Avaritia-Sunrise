"""Generates Avaritia's animated masked cosmic overlay sprites and starfield atlas.

Run standalone:
  ~/code/avaritia-port/.venv/bin/python tools/make_cosmic.py          (writes)
  ~/code/avaritia-port/.venv/bin/python tools/make_cosmic.py --check  (verifies)

Also imported and called by tools/make_content.py so `make_content.py --check`
validates all generated textures in one pass.
"""

import io
import json
import math
import os
import sys

from PIL import Image

ID = "avaritia"
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ORIG = os.path.join(HERE, "orig", "avaritia")

# Cosmic item masks under orig/avaritia/textures/items/<mask>.png ->
# generated animated overlay assets/avaritia/textures/item/cosmic_<out>.png (+ .mcmeta).
COSMIC_ITEM_MASKS = [
    ("infinity_sword_mask", "infinity_sword"),
    ("infinity_bow_standby_mask", "infinity_bow_standby"),
    ("infinity_bow_pulling_mask_0", "infinity_bow_pulling_0"),
    ("infinity_bow_pulling_mask_1", "infinity_bow_pulling_1"),
    ("infinity_bow_pulling_mask_2", "infinity_bow_pulling_2"),
    ("infinity_armor_0_mask", "infinity_armor_0"),
    ("infinity_armor_1_mask", "infinity_armor_1"),
    ("infinity_armor_2_mask", "infinity_armor_2"),
    ("infinity_armor_3_mask", "infinity_armor_3"),
    ("mattercluster_mask", "mattercluster"),
    ("mattercluster_full_mask", "mattercluster_full"),
]

ARMOR_COSMIC_FRAMES = 8


def _hash2d(x, y, seed):
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / float(0x1000000)


def _clamp_u8(v):
    iv = int(round(v * 255.0))
    return 0 if iv < 0 else (255 if iv > 255 else iv)


def _cosmic_pixel(x, y, width, height, phase, seed):
    """Evaluate one pixel of the looping cosmic starfield (0 <= phase < 1).

    Palette matches GTNHLib's UniversiumShader:
      bgColor = (0.1, 0.225 + 0.075*sin(2pi*p), 0.3 + 0.05*cos(2pi*p))
      starColor = rand * (0.3, 0.4, 0.3) + (0.4, 0.6, 0.7)
    """
    ang = phase * math.tau
    r = 0.07 + 0.03 * math.sin(ang + (x + y) * 0.12)
    g = 0.18 + 0.075 * math.sin(ang + y * 0.08)
    b = 0.28 + 0.06 * math.cos(ang + x * 0.08)

    # 3 parallax star layers drifting seamlessly across the tile.
    for layer in range(3):
        speed_y = layer + 1
        speed_x = 1 if layer == 1 else 0
        sy = (y + int(round(phase * height * speed_y))) % height
        sx = (x + int(round(phase * width * speed_x))) % width
        h = _hash2d(sx, sy, seed + layer * 97)
        threshold = 0.90 - layer * 0.025
        if h > threshold:
            # Twinkle smoothly over the cycle so frame N-1 wraps cleanly to frame 0.
            twinkle_phase = _hash2d(sx, sy, seed + layer * 97 + 13) * math.tau
            twinkle = 0.55 + 0.45 * math.sin(ang * (layer + 1) + twinkle_phase)
            intensity = ((h - threshold) / (1.0 - threshold)) * (0.65 + 0.35 * twinkle)
            cr = _hash2d(sx, sy, seed + layer * 97 + 1) * 0.3 + 0.4
            cg = _hash2d(sx, sy, seed + layer * 97 + 2) * 0.4 + 0.6
            cb = _hash2d(sx, sy, seed + layer * 97 + 3) * 0.3 + 0.7
            r += cr * intensity
            g += cg * intensity
            b += cb * intensity

    return (_clamp_u8(r), _clamp_u8(g), _clamp_u8(b))


def _png_bytes(img):
    buf = io.BytesIO()
    img.save(buf, format="PNG", compress_level=9)
    return buf.getvalue()


def render_masked_strip(mask_path, seed, frametime=2):
    """Return (png_bytes, mcmeta_dict) for an animated cosmic overlay matching mask_path."""
    mask = Image.open(mask_path).convert("RGBA")
    w, h = mask.size
    src_frames = max(1, h // w)
    # 16 frames for static masks, 18 frames (2x 9) for 9-frame animated masks.
    out_frames = 16 if src_frames == 1 else (src_frames * 2 if src_frames <= 9 else src_frames)

    strip = Image.new("RGBA", (w, w * out_frames), (0, 0, 0, 0))
    mask_px = mask.load()
    out_px = strip.load()

    for f in range(out_frames):
        phase = f / float(out_frames)
        src_f = f % src_frames
        y_src_base = src_f * w
        y_dst_base = f * w
        for y in range(w):
            for x in range(w):
                _, _, _, a = mask_px[x, y_src_base + y]
                if a == 0:
                    continue
                r, g, b = _cosmic_pixel(x, y, w, w, phase, seed)
                out_px[x, y_dst_base + y] = (r, g, b, a)

    mcmeta = {"animation": {"frametime": frametime}}
    return _png_bytes(strip), mcmeta


def render_entity_frames(mask_path, num_frames, seed):
    """Return a list of `num_frames` 64x64 RGBA PNG byte buffers for posed entity layers."""
    mask = Image.open(mask_path).convert("RGBA")
    w, h = mask.size
    src_frames = max(1, h // w)
    mask_px = mask.load()
    frames = []

    for f in range(num_frames):
        phase = f / float(num_frames)
        src_f = (f * src_frames) // num_frames
        y_src_base = src_f * w
        img = Image.new("RGBA", (w, w), (0, 0, 0, 0))
        out_px = img.load()
        for y in range(w):
            for x in range(w):
                _, _, _, a = mask_px[x, y_src_base + y]
                if a == 0:
                    continue
                r, g, b = _cosmic_pixel(x, y, w, w, phase, seed)
                out_px[x, y] = (r, g, b, a)
        frames.append(_png_bytes(img))
    return frames


def render_cosmic_star_atlas():
    """Generate a 160x16 RGBA atlas of 10 distinct 16x16 star/sparkle tiles for universium.fsh.

    `universium.fsh` samples `cosmicTexture` across 10 horizontal slots (uSize = 1/10)
    and uses `tcol.r` as the star mask intensity.
    """
    tile_size = 16
    count = 10
    img = Image.new("RGBA", (tile_size * count, tile_size), (0, 0, 0, 255))
    px = img.load()

    def put_glow(tile, cx, cy, radius, strength=1.0):
        x0 = tile * tile_size
        for y in range(tile_size):
            for x in range(tile_size):
                dx = (x + 0.5) - cx
                dy = (y + 0.5) - cy
                d = math.hypot(dx, dy)
                if d < radius:
                    v = ((1.0 - d / radius) ** 1.8) * strength
                    cur = px[x0 + x, y][0] / 255.0
                    c = _clamp_u8(min(1.0, cur + v))
                    px[x0 + x, y] = (c, c, c, 255)

    def put_sparkle(tile, cx, cy, arm, strength=1.0):
        x0 = tile * tile_size
        for y in range(tile_size):
            for x in range(tile_size):
                dx = abs((x + 0.5) - cx)
                dy = abs((y + 0.5) - cy)
                v = 0.0
                if dx < 1.1 and dy < arm:
                    v = max(v, (1.0 - dy / arm) * (1.0 - dx / 1.1))
                if dy < 1.1 and dx < arm:
                    v = max(v, (1.0 - dx / arm) * (1.0 - dy / 1.1))
                if v > 0.0:
                    cur = px[x0 + x, y][0] / 255.0
                    c = _clamp_u8(min(1.0, cur + v * strength))
                    px[x0 + x, y] = (c, c, c, 255)

    # 10 varied star/sparkle motifs matching the 10-icon strip expected by universium.fsh.
    put_sparkle(0, 8.0, 8.0, 6.5, 1.0)
    put_glow(0, 8.0, 8.0, 2.5, 0.9)

    put_sparkle(1, 8.0, 8.0, 4.5, 0.95)
    put_glow(1, 8.0, 8.0, 2.0, 0.85)

    put_glow(2, 8.0, 8.0, 3.2, 1.0)

    put_glow(3, 5.0, 6.0, 2.2, 0.9)
    put_glow(3, 11.0, 10.0, 1.8, 0.8)

    put_sparkle(4, 8.0, 8.0, 7.0, 0.85)
    put_glow(4, 8.0, 8.0, 3.5, 0.6)

    put_glow(5, 8.0, 8.0, 2.0, 0.95)
    put_glow(5, 4.0, 11.0, 1.6, 0.7)
    put_glow(5, 12.0, 5.0, 1.6, 0.7)

    put_sparkle(6, 7.5, 7.5, 5.5, 0.9)
    put_glow(6, 12.0, 12.0, 1.8, 0.65)

    put_glow(7, 8.0, 8.0, 4.5, 0.55)
    put_glow(7, 8.0, 8.0, 2.0, 0.9)

    put_sparkle(8, 8.0, 8.0, 3.5, 1.0)

    put_glow(9, 8.0, 8.0, 1.6, 0.95)

    return _png_bytes(img)


def generate_files():
    """Return a dict of {repo-relative path: bytes} for all generated cosmic assets."""
    files = {}

    # 1. Animated cosmic item overlays.
    for idx, (mask_name, out_name) in enumerate(COSMIC_ITEM_MASKS):
        mask_path = os.path.join(ORIG, "textures", "items", f"{mask_name}.png")
        png_bytes, mcmeta = render_masked_strip(mask_path, seed=101 + idx * 31)
        files[f"assets/{ID}/textures/item/cosmic_{out_name}.png"] = png_bytes
        files[f"assets/{ID}/textures/item/cosmic_{out_name}.png.mcmeta"] = (
            json.dumps(mcmeta, indent=2) + "\n"
        ).encode("utf-8")

    # 2. Animated cosmic worn-armour and wing overlays (entity textures, 8 frames each).
    armor_mask = os.path.join(ORIG, "textures", "items", "infinity_armor_mask.png")
    for f, data in enumerate(render_entity_frames(armor_mask, ARMOR_COSMIC_FRAMES, seed=701)):
        files[f"assets/{ID}/textures/entity/infinity_armor_cosmic_{f}.png"] = data

    wing_mask = os.path.join(ORIG, "textures", "items", "infinity_armor_wingmask.png")
    for f, data in enumerate(render_entity_frames(wing_mask, ARMOR_COSMIC_FRAMES, seed=809)):
        files[f"assets/{ID}/textures/entity/infinity_armor_wing_cosmic_{f}.png"] = data

    # 3. Starfield tile strip for the world universium shader.
    files[f"assets/{ID}/textures/misc/cosmic_stars.png"] = render_cosmic_star_atlas()

    return files


def main():
    check = "--check" in sys.argv[1:]
    generated = generate_files()
    if check:
        changed = []
        for rel, data in sorted(generated.items()):
            path = os.path.join(HERE, rel)
            if not os.path.exists(path):
                changed.append(rel)
                continue
            with open(path, "rb") as f:
                if f.read() != data:
                    changed.append(rel)
        if changed:
            print(f"make_cosmic --check: {len(changed)} files differ, e.g. {changed[:5]}")
            sys.exit(1)
        print(f"make_cosmic --check: {len(generated)} generated cosmic files match.")
        return

    for rel, data in sorted(generated.items()):
        path = os.path.join(HERE, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(data)
    print(f"make_cosmic: wrote {len(generated)} cosmic asset files.")


if __name__ == "__main__":
    main()
