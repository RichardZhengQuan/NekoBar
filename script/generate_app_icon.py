#!/usr/bin/env python3
import os
import shutil
import struct
import zlib


ROOT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
RESOURCE_DIR = os.path.join(ROOT_DIR, "Sources", "NekoBar", "Resources")
SOURCE_PNG = os.path.join(RESOURCE_DIR, "AppIconSource.png")
ICONSET_DIR = os.path.join(RESOURCE_DIR, "AppIcon.iconset")
ICNS_PATH = os.path.join(RESOURCE_DIR, "AppIcon.icns")

ART_SIZE = 1280
SOURCE_SIZE = 1024
BLOCK = 26
WHITE = (255, 255, 255, 255)
BLACK = (0, 0, 0, 255)


def write_png(path, width, height, pixels):
    rows = []
    for y in range(height):
        offset = y * width * 4
        rows.append(b"\x00" + bytes(pixels[offset:offset + width * 4]))
    raw = b"".join(rows)

    def chunk(kind, data):
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

    with open(path, "wb") as handle:
        handle.write(b"\x89PNG\r\n\x1a\n")
        handle.write(chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)))
        handle.write(chunk(b"IDAT", zlib.compress(raw, 9)))
        handle.write(chunk(b"IEND", b""))


def encode_png(width, height, pixels):
    rows = []
    for y in range(height):
        offset = y * width * 4
        rows.append(b"\x00" + bytes(pixels[offset:offset + width * 4]))
    raw = b"".join(rows)

    def chunk(kind, data):
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

    return b"".join([
        b"\x89PNG\r\n\x1a\n",
        chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)),
        chunk(b"IDAT", zlib.compress(raw, 9)),
        chunk(b"IEND", b""),
    ])


def write_icns(path, images):
    entries = []
    for code, width, height, pixels in images:
        png_data = encode_png(width, height, pixels)
        entries.append(code.encode("ascii") + struct.pack(">I", len(png_data) + 8) + png_data)

    payload = b"".join(entries)
    with open(path, "wb") as handle:
        handle.write(b"icns" + struct.pack(">I", len(payload) + 8) + payload)


def make_canvas(size):
    return list(BLACK) * (size * size)


def fill_rect(pixels, size, x, y, width, height, color=WHITE):
    scale = size / ART_SIZE
    left = max(0, int(round(x * scale)))
    top = max(0, int(round(y * scale)))
    right = min(size, int(round((x + width) * scale)))
    bottom = min(size, int(round((y + height) * scale)))
    for py in range(top, bottom):
        row = py * size * 4
        for px in range(left, right):
            idx = row + px * 4
            pixels[idx:idx + 4] = color


def draw_block(pixels, size, cx, cy, block=BLOCK, color=WHITE):
    fill_rect(
        pixels,
        size,
        cx - block / 2,
        cy - block / 2,
        block,
        block,
        color,
    )


def draw_segment(pixels, size, start, end, block=BLOCK, color=WHITE):
    x1, y1 = start
    x2, y2 = end
    dx = x2 - x1
    dy = y2 - y1
    steps = max(1, int(max(abs(dx), abs(dy)) / (block * 0.85)))

    for step in range(steps + 1):
        t = step / steps
        x = x1 + dx * t
        y = y1 + dy * t
        draw_block(pixels, size, x, y, block, color)


def draw_path(pixels, size, points, block=BLOCK, color=WHITE):
    for index in range(len(points) - 1):
        draw_segment(pixels, size, points[index], points[index + 1], block, color)


def draw_icon(size):
    pixels = make_canvas(size)

    # Ground and paws.
    draw_segment(pixels, size, (0, 920), (92, 920), 28)
    draw_path(pixels, size, [(92, 920), (92, 865), (122, 835), (170, 800), (270, 800), (310, 835), (335, 920)], 28)
    draw_segment(pixels, size, (335, 920), (835, 920), 28)
    draw_path(pixels, size, [(835, 920), (835, 865), (870, 825), (920, 800), (1028, 800), (1064, 835), (1090, 920)], 28)
    draw_segment(pixels, size, (1090, 920), (1280, 920), 28)
    fill_rect(pixels, size, 154, 900, 24, 64)
    fill_rect(pixels, size, 218, 900, 24, 64)
    fill_rect(pixels, size, 920, 900, 24, 64)
    fill_rect(pixels, size, 986, 900, 24, 64)

    # Head outline and ears.
    draw_path(
        pixels,
        size,
        [
            (174, 500),
            (174, 265),
            (225, 252),
            (270, 265),
            (325, 320),
            (385, 380),
            (452, 436),
            (470, 424),
            (665, 424),
            (692, 450),
            (730, 410),
            (790, 350),
            (850, 292),
            (900, 252),
            (962, 252),
            (964, 502),
        ],
        28,
    )
    draw_path(pixels, size, [(174, 500), (203, 570), (225, 630), (203, 705), (176, 720), (176, 800)], 28)
    draw_path(pixels, size, [(964, 502), (932, 555), (920, 635), (940, 705), (972, 745), (972, 800)], 28)

    # Eyes.
    fill_rect(pixels, size, 320, 662, 122, 126)
    fill_rect(pixels, size, 350, 690, 76, 100, BLACK)
    fill_rect(pixels, size, 424, 690, 42, 100)
    fill_rect(pixels, size, 348, 662, 100, 28)
    fill_rect(pixels, size, 348, 790, 112, 28)

    fill_rect(pixels, size, 668, 690, 42, 100)
    fill_rect(pixels, size, 710, 662, 102, 126)
    fill_rect(pixels, size, 710, 690, 54, 100, BLACK)
    fill_rect(pixels, size, 710, 662, 100, 28)
    fill_rect(pixels, size, 690, 790, 112, 28)

    # Nose.
    fill_rect(pixels, size, 552, 836, 56, 28)
    fill_rect(pixels, size, 570, 862, 24, 28)

    # Tail and right body contour.
    draw_path(
        pixels,
        size,
        [
            (1068, 530),
            (1068, 420),
            (1115, 385),
            (1190, 385),
            (1240, 430),
            (1240, 685),
            (1210, 735),
            (1170, 790),
            (1170, 920),
        ],
        28,
    )
    draw_path(pixels, size, [(1105, 535), (1150, 570), (1150, 700), (1100, 750), (1060, 805)], 28)
    draw_path(pixels, size, [(1000, 790), (1050, 790), (1070, 820), (1070, 855)], 28)
    draw_segment(pixels, size, (1035, 840), (1070, 840), 28)

    return pixels


def resize_nearest(source, source_size, target_size):
    target = [0] * (target_size * target_size * 4)
    for y in range(target_size):
        sy = min(source_size - 1, int(y * source_size / target_size))
        for x in range(target_size):
            sx = min(source_size - 1, int(x * source_size / target_size))
            source_idx = (sy * source_size + sx) * 4
            target_idx = (y * target_size + x) * 4
            target[target_idx:target_idx + 4] = source[source_idx:source_idx + 4]
    return target


def main():
    os.makedirs(RESOURCE_DIR, exist_ok=True)
    if os.path.isdir(ICONSET_DIR):
        shutil.rmtree(ICONSET_DIR)
    os.makedirs(ICONSET_DIR)

    source = draw_icon(SOURCE_SIZE)
    write_png(SOURCE_PNG, SOURCE_SIZE, SOURCE_SIZE, source)

    iconset_sizes = [
        ("icon_16x16.png", 16),
        ("icon_16x16@2x.png", 32),
        ("icon_32x32.png", 32),
        ("icon_32x32@2x.png", 64),
        ("icon_128x128.png", 128),
        ("icon_128x128@2x.png", 256),
        ("icon_256x256.png", 256),
        ("icon_256x256@2x.png", 512),
        ("icon_512x512.png", 512),
        ("icon_512x512@2x.png", 1024),
    ]

    rendered = {}
    for filename, size in iconset_sizes:
        pixels = source if size == SOURCE_SIZE else resize_nearest(source, SOURCE_SIZE, size)
        rendered[size] = pixels
        write_png(os.path.join(ICONSET_DIR, filename), size, size, pixels)

    write_icns(ICNS_PATH, [
        ("icp4", 16, 16, rendered[16]),
        ("icp5", 32, 32, rendered[32]),
        ("icp6", 64, 64, rendered[64]),
        ("ic07", 128, 128, rendered[128]),
        ("ic08", 256, 256, rendered[256]),
        ("ic09", 512, 512, rendered[512]),
        ("ic10", 1024, 1024, rendered[1024]),
    ])
    print(f"Wrote {ICNS_PATH}")


if __name__ == "__main__":
    main()
