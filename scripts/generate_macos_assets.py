#!/usr/bin/env python3
"""
Generate zero-EXIF monochrome macOS AppIcon.icns and 18 static atmospheric weather wallpapers
for CirroPane for macOS using Python 3 standard library + macOS iconutil only.
"""

import math
import os
import shutil
import struct
import subprocess
import tempfile
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RESOURCES_DIR = os.path.join(ROOT, "Resources")
WALLPAPERS_DIR = os.path.join(RESOURCES_DIR, "Wallpapers")
ICNS_PATH = os.path.join(RESOURCES_DIR, "AppIcon.icns")


def write_png(path: str, width: int, height: int, rgba_bytes: bytes) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)

    def chunk(chunk_type: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(chunk_type + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + chunk_type + data + struct.pack(">I", crc)

    stride = width * 4
    raw = bytearray()
    for y in range(height):
        raw.append(0)
        start = y * stride
        raw.extend(rgba_bytes[start : start + stride])

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), level=6)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def clamp_byte(v: float) -> int:
    if v <= 0.0:
        return 0
    if v >= 255.0:
        return 255
    return int(v + 0.5)


def blend_over(buf: bytearray, w: int, h: int, x: int, y: int, r: int, g: int, b: int, alpha: float) -> None:
    if x < 0 or x >= w or y < 0 or y >= h or alpha <= 0.0:
        return
    if alpha > 1.0:
        alpha = 1.0
    idx = (y * w + x) * 4
    inv = 1.0 - alpha
    buf[idx] = clamp_byte(r * alpha + buf[idx] * inv)
    buf[idx + 1] = clamp_byte(g * alpha + buf[idx + 1] * inv)
    buf[idx + 2] = clamp_byte(b * alpha + buf[idx + 2] * inv)
    buf[idx + 3] = 255


def draw_disc(buf: bytearray, w: int, h: int, cx: float, cy: float, radius: float, color: tuple, max_alpha: float, soft: float = 0.0) -> None:
    r, g, b = color
    x0 = max(0, int(cx - radius - 2))
    x1 = min(w - 1, int(cx + radius + 2))
    y0 = max(0, int(cy - radius - 2))
    y1 = min(h - 1, int(cy + radius + 2))
    for y in range(y0, y1 + 1):
        dy = y - cy
        for x in range(x0, x1 + 1):
            dist = math.hypot(x - cx, dy)
            if dist <= radius:
                a = max_alpha * ((1.0 - dist / radius) ** soft) if soft > 0.0 else max_alpha * max(0.0, min(1.0, radius - dist + 0.5))
                blend_over(buf, w, h, x, y, r, g, b, a)


def draw_ellipse(buf: bytearray, w: int, h: int, cx: float, cy: float, rx: float, ry: float, color: tuple, max_alpha: float) -> None:
    r, g, b = color
    x0 = max(0, int(cx - rx - 2))
    x1 = min(w - 1, int(cx + rx + 2))
    y0 = max(0, int(cy - ry - 2))
    y1 = min(h - 1, int(cy + ry + 2))
    for y in range(y0, y1 + 1):
        ny = (y - cy) / ry
        ny2 = ny * ny
        if ny2 > 1.02:
            continue
        for x in range(x0, x1 + 1):
            nx = (x - cx) / rx
            d = math.sqrt(nx * nx + ny2)
            if d < 1.0:
                blend_over(buf, w, h, x, y, r, g, b, max_alpha * min(1.0, (1.0 - d) * 3.0))


def draw_line(buf: bytearray, w: int, h: int, x0: float, y0: float, x1: float, y1: float, thickness: float, color: tuple, alpha: float) -> None:
    r, g, b = color
    dx, dy = x1 - x0, y1 - y0
    length = math.hypot(dx, dy)
    if length < 0.001:
        return
    steps = int(length * 1.4) + 1
    rad = thickness * 0.5
    for i in range(steps + 1):
        t = i / steps
        px, py = x0 + dx * t, y0 + dy * t
        for y in range(max(0, int(py - rad - 1)), min(h, int(py + rad + 2))):
            for x in range(max(0, int(px - rad - 1)), min(w, int(px + rad + 2))):
                d = math.hypot(x - px, y - py)
                if d <= rad + 0.6:
                    blend_over(buf, w, h, x, y, r, g, b, alpha * max(0.0, min(1.0, rad + 0.6 - d)))


def generate_monochrome_icon(size: int) -> bytes:
    """Original CirroPane monochrome macOS icon: rounded black tile + crisp white pane + two cirrus wisps."""
    buf = bytearray(size * size * 4)
    samples = (0.25, 0.75) if size <= 256 else (0.5,)
    norm = float(len(samples) * len(samples))
    for y in range(size):
        for x in range(size):
            accum_r = 0.0
            accum_a = 0.0
            for sy in samples:
                v = (y + sy) / size
                for sx in samples:
                    u = (x + sx) / size
                    # Outer macOS squircle-like rounded tile (inset 0.08..0.92, radius 0.20)
                    rad = 0.20
                    qx = abs(u - 0.5) - (0.42 - rad)
                    qy = abs(v - 0.5) - (0.42 - rad)
                    sdf = math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - rad
                    if sdf > 0.0:
                        continue
                    accum_a += 1.0
                    is_white = False
                    b_rad = 0.09
                    bx = abs(u - 0.5) - (0.29 - b_rad)
                    by = abs(v - 0.5) - (0.29 - b_rad)
                    b_sdf = math.hypot(max(bx, 0.0), max(by, 0.0)) + min(max(bx, by), 0.0) - b_rad
                    if -0.048 <= b_sdf <= 0.0:
                        is_white = True
                    if b_sdf < -0.02 and 0.31 <= v <= 0.35:
                        is_white = True
                    if b_sdf < -0.02:
                        for dot_x in (0.29, 0.35, 0.41):
                            if math.hypot(u - dot_x, v - 0.27) <= 0.021:
                                is_white = True
                    if b_sdf < -0.048 and v > 0.36:
                        y1 = 0.52 - 0.055 * math.sin((u - 0.27) * math.pi / 0.46)
                        if 0.27 <= u <= 0.73 and abs(v - y1) <= 0.035:
                            is_white = True
                        y2 = 0.65 - 0.048 * math.sin((u - 0.31) * math.pi / 0.40)
                        if 0.31 <= u <= 0.71 and abs(v - y2) <= 0.032:
                            is_white = True
                    if is_white:
                        accum_r += 1.0
            idx = (y * size + x) * 4
            if accum_a > 0.0:
                val = clamp_byte(255.0 * (accum_r / accum_a))
                buf[idx] = val
                buf[idx + 1] = val
                buf[idx + 2] = val
                buf[idx + 3] = clamp_byte(255.0 * (accum_a / norm))
            else:
                buf[idx : idx + 4] = b"\x00\x00\x00\x00"
    return bytes(buf)


def build_icns() -> None:
    tmp = tempfile.mkdtemp(prefix="cirropane_iconset_")
    iconset = os.path.join(tmp, "AppIcon.iconset")
    os.makedirs(iconset, exist_ok=True)
    try:
        sizes = [
            ("icon_16x16.png", 16),
            ("icon_16x16@2x.png", 32),
            ("icon_32x32.png", 32),
            ("icon_32x32@2x.png", 64),
            ("icon_128x128.png", 128),
            ("icon_128x128@2x.png", 256),
            ("icon_256x256.png", 256),
            ("icon_256x256@2x.png", 512),
            ("icon_512x512.png", 512),
        ]
        rendered = {}
        for fname, sz in sizes:
            if sz not in rendered:
                rendered[sz] = generate_monochrome_icon(sz)
            write_png(os.path.join(iconset, fname), sz, sz, rendered[sz])
        subprocess.run(["iconutil", "-c", "icns", iconset, "-o", ICNS_PATH], check=True)
        print(f"Generated {ICNS_PATH}")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def generate_wallpaper(preset_id: str, width: int = 1280, height: int = 720) -> bytes:
    """Generate a crisp, static, zero-animation atmospheric desktop wallpaper PNG."""
    palettes = {
        "clear-day": ((20, 72, 146), (52, 134, 212), (110, 184, 240)),
        "clear-night": ((8, 13, 30), (16, 28, 64), (26, 44, 90)),
        "partly-cloudy-day": ((36, 86, 146), (76, 132, 186), (132, 174, 214)),
        "partly-cloudy-night": ((14, 22, 44), (28, 44, 78), (44, 64, 102)),
        "overcast-day": ((70, 82, 98), (104, 118, 134), (136, 148, 162)),
        "overcast-night": ((20, 26, 36), (36, 44, 58), (52, 62, 78)),
        "fog-day": ((96, 110, 124), (132, 144, 156), (168, 178, 188)),
        "fog-night": ((26, 36, 44), (44, 58, 70), (62, 78, 90)),
        "rain-day": ((30, 54, 84), (50, 80, 116), (72, 106, 142)),
        "rain-night": ((12, 22, 38), (24, 40, 66), (36, 58, 88)),
        "thunderstorm-day": ((32, 34, 48), (52, 54, 74), (72, 72, 94)),
        "thunderstorm-night": ((12, 12, 24), (24, 22, 44), (38, 34, 64)),
        "snow-day": ((84, 116, 148), (124, 154, 184), (162, 188, 212)),
        "snow-night": ((18, 32, 54), (34, 54, 86), (50, 76, 112)),
        "blizzard-day": ((104, 124, 144), (144, 164, 184), (178, 194, 210)),
        "blizzard-night": ((22, 36, 54), (42, 60, 86), (62, 84, 112)),
        "windy-day": ((24, 92, 122), (52, 134, 164), (88, 168, 194)),
        "windy-night": ((12, 32, 46), (24, 54, 74), (38, 76, 100)),
    }

    c_top, c_mid, c_bot = palettes[preset_id]
    buf = bytearray(width * height * 4)

    for y in range(height):
        vy = y / max(1, height - 1)
        if vy < 0.55:
            t = vy / 0.55
            r = clamp_byte(c_top[0] * (1.0 - t) + c_mid[0] * t)
            g = clamp_byte(c_top[1] * (1.0 - t) + c_mid[1] * t)
            b = clamp_byte(c_top[2] * (1.0 - t) + c_mid[2] * t)
        else:
            t = (vy - 0.55) / 0.45
            r = clamp_byte(c_mid[0] * (1.0 - t) + c_bot[0] * t)
            g = clamp_byte(c_mid[1] * (1.0 - t) + c_bot[1] * t)
            b = clamp_byte(c_mid[2] * (1.0 - t) + c_bot[2] * t)
        row = bytes((r, g, b, 255)) * width
        start = y * width * 4
        buf[start : start + width * 4] = row

    def prng(seed: int):
        s = seed
        while True:
            s = (1103515245 * s + 12345) & 0x7FFFFFFF
            yield s / 0x7FFFFFFF

    rng = prng(sum(ord(ch) * (i + 1) for i, ch in enumerate(preset_id)))
    is_night = preset_id.endswith("-night")

    if preset_id == "clear-day":
        draw_disc(buf, width, height, width * 0.78, height * 0.24, 240, (255, 236, 168), 0.36, soft=2.2)
        draw_disc(buf, width, height, width * 0.78, height * 0.24, 68, (255, 248, 212), 0.76, soft=1.4)
    elif preset_id == "clear-night":
        draw_disc(buf, width, height, width * 0.78, height * 0.24, 150, (190, 214, 255), 0.22, soft=2.4)
        draw_disc(buf, width, height, width * 0.78, height * 0.24, 38, (240, 246, 255), 0.85)
        draw_disc(buf, width, height, width * 0.78 + 14, height * 0.24 - 6, 35, c_top, 0.94)
        for _ in range(95):
            draw_disc(buf, width, height, width * next(rng), height * (0.04 + 0.78 * next(rng)), 1.2 + next(rng) * 1.4, (242, 248, 255), 0.45 + 0.45 * next(rng))
    elif preset_id.startswith("partly-cloudy"):
        if not is_night:
            draw_disc(buf, width, height, width * 0.76, height * 0.22, 180, (255, 238, 182), 0.32, soft=2.2)
        else:
            for _ in range(45):
                draw_disc(buf, width, height, width * next(rng), height * (0.05 + 0.55 * next(rng)), 1.2, (235, 242, 255), 0.50)
        col = (242, 248, 255) if not is_night else (130, 150, 184)
        for cx, cy, rx, ry, a in [(0.28, 0.46, 220, 62, 0.22), (0.64, 0.38, 240, 68, 0.26), (0.80, 0.52, 260, 74, 0.28)]:
            draw_ellipse(buf, width, height, width * cx, height * cy, rx, ry, col, a)
    elif preset_id.startswith("overcast"):
        col = (218, 226, 236) if not is_night else (96, 108, 126)
        for cx, cy, rx, ry, a in [(0.22, 0.34, 340, 86, 0.16), (0.55, 0.48, 380, 96, 0.20), (0.84, 0.38, 340, 88, 0.22)]:
            draw_ellipse(buf, width, height, width * cx, height * cy, rx, ry, col, a)
    elif preset_id.startswith("fog"):
        col = (240, 246, 252) if not is_night else (148, 168, 184)
        for cy, ry, a in [(0.34, 52, 0.16), (0.56, 68, 0.22), (0.78, 76, 0.26)]:
            draw_ellipse(buf, width, height, width * 0.5, height * cy, 720, ry, col, a)
    elif preset_id.startswith("rain"):
        col = (206, 230, 254) if not is_night else (154, 188, 230)
        for _ in range(95):
            rx = width * next(rng)
            ry = height * (0.04 + 0.80 * next(rng))
            ln = 42 + 46 * next(rng)
            draw_line(buf, width, height, rx, ry, rx - ln * 0.32, ry + ln, 1.5, col, 0.26 + 0.26 * next(rng))
    elif preset_id.startswith("thunderstorm"):
        draw_disc(buf, width, height, width * 0.72, height * 0.38, 220, (255, 206, 92), 0.24, soft=2.3)
        bx = width * 0.74
        bolt = [(bx, 90), (bx - 36, 240), (bx - 4, 240), (bx - 48, 430)]
        for (x0, y0), (x1, y1) in zip(bolt, bolt[1:]):
            draw_line(buf, width, height, x0, y0, x1, y1, 3.8, (255, 228, 138), 0.82)
        for _ in range(65):
            rx = width * next(rng)
            ry = height * (0.06 + 0.78 * next(rng))
            ln = 36 + 38 * next(rng)
            draw_line(buf, width, height, rx, ry, rx - ln * 0.30, ry + ln, 1.4, (186, 202, 228), 0.24)
    elif preset_id.startswith("snow"):
        for _ in range(110):
            draw_disc(buf, width, height, width * next(rng), height * next(rng), 2.0 + 3.2 * next(rng), (255, 255, 255), 0.45 + 0.45 * next(rng), soft=0.8)
    elif preset_id.startswith("blizzard"):
        for _ in range(120):
            rx = width * next(rng)
            ry = height * next(rng)
            ln = 32 + 44 * next(rng)
            draw_line(buf, width, height, rx, ry, rx - ln * 0.95, ry + ln * 0.42, 2.0, (255, 255, 255), 0.30 + 0.34 * next(rng))
        for _ in range(65):
            draw_disc(buf, width, height, width * next(rng), height * next(rng), 2.2 + 2.6 * next(rng), (255, 255, 255), 0.62, soft=0.6)
    elif preset_id.startswith("windy"):
        col = (224, 248, 255) if not is_night else (150, 208, 226)
        for base_y, amp, start_x, span, alpha in [
            (0.28, 22.0, 0.10, 0.78, 0.32),
            (0.48, 26.0, 0.16, 0.74, 0.38),
            (0.68, 20.0, 0.08, 0.82, 0.28),
        ]:
            pts = [(width * (start_x + span * (s / 35.0)), height * base_y + math.sin((s / 35.0) * math.pi * 2.4) * amp) for s in range(36)]
            for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
                draw_line(buf, width, height, x0, y0, x1, y1, 2.8, col, alpha)

    return bytes(buf)


def main() -> None:
    os.makedirs(WALLPAPERS_DIR, exist_ok=True)
    build_icns()

    presets = [
        "clear-day", "clear-night",
        "partly-cloudy-day", "partly-cloudy-night",
        "overcast-day", "overcast-night",
        "fog-day", "fog-night",
        "rain-day", "rain-night",
        "thunderstorm-day", "thunderstorm-night",
        "snow-day", "snow-night",
        "blizzard-day", "blizzard-night",
        "windy-day", "windy-night",
    ]
    for preset in presets:
        out = os.path.join(WALLPAPERS_DIR, f"{preset}.png")
        write_png(out, 1280, 720, generate_wallpaper(preset))
        print(f"Generated {os.path.relpath(out, ROOT)}")


if __name__ == "__main__":
    main()
