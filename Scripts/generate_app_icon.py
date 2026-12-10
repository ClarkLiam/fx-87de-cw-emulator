#!/usr/bin/env python3
"""Generate the logo-free macOS app icon from standard-library drawing primitives."""

from __future__ import annotations

import struct
import zlib
from pathlib import Path

SIZE = 1024
OUTPUT = Path(__file__).parents[1] / "Sources/Fx87DECWEmulator/Assets.xcassets/AppIcon.appiconset"


def rounded_rectangle(pixels: bytearray, x0: int, y0: int, x1: int, y1: int,
                      radius: int, color: tuple[int, int, int]) -> None:
    width = x1 - x0
    for y in range(max(0, y0), min(SIZE, y1)):
        nearest_y = min(max(y, y0 + radius), y1 - radius - 1)
        row_offset = y * SIZE
        for x in range(max(0, x0), min(SIZE, x1)):
            nearest_x = min(max(x, x0 + radius), x1 - radius - 1)
            dx = x - nearest_x
            dy = y - nearest_y
            if dx * dx + dy * dy <= radius * radius:
                offset = (row_offset + x) * 3
                pixels[offset:offset + 3] = bytes(color)


def gradient() -> bytearray:
    pixels = bytearray(SIZE * SIZE * 3)
    top = (39, 48, 52)
    bottom = (12, 17, 20)
    for y in range(SIZE):
        blend = y / (SIZE - 1)
        color = tuple(round(top[i] * (1 - blend) + bottom[i] * blend) for i in range(3))
        row = bytes(color) * SIZE
        start = y * SIZE * 3
        pixels[start:start + len(row)] = row
    return pixels


def draw_icon() -> bytearray:
    pixels = gradient()

    rounded_rectangle(pixels, 145, 105, 879, 925, 112, (5, 8, 10))
    rounded_rectangle(pixels, 155, 115, 869, 915, 105, (150, 156, 153))
    rounded_rectangle(pixels, 174, 134, 850, 896, 88, (189, 193, 188))

    rounded_rectangle(pixels, 225, 238, 799, 450, 31, (42, 49, 47))
    rounded_rectangle(pixels, 244, 257, 780, 431, 19, (161, 177, 161))

    # A quiet, unlit dot matrix suggests the calculator display without branding.
    for row in range(21):
        for column in range(64):
            x = 263 + column * 7
            y = 273 + row * 7
            rounded_rectangle(pixels, x, y, x + 3, y + 3, 1, (143, 159, 145))

    key_colors = [
        (65, 72, 75), (65, 72, 75), (65, 72, 75), (65, 72, 75), (55, 81, 137),
        (199, 203, 198), (199, 203, 198), (199, 203, 198), (199, 203, 198), (176, 181, 176),
        (199, 203, 198), (199, 203, 198), (199, 203, 198), (199, 203, 198), (176, 181, 176),
        (199, 203, 198), (199, 203, 198), (199, 203, 198), (199, 203, 198), (176, 181, 176),
        (199, 203, 198), (199, 203, 198), (199, 203, 198), (199, 203, 198), (55, 81, 137),
    ]
    key_width = 91
    key_height = 54
    gap_x = 18
    gap_y = 20
    start_x = 223
    start_y = 505
    for index, color in enumerate(key_colors):
        row, column = divmod(index, 5)
        x = start_x + column * (key_width + gap_x)
        y = start_y + row * (key_height + gap_y)
        rounded_rectangle(pixels, x + 3, y + 6, x + key_width + 3, y + key_height + 7, 17, (79, 84, 83))
        rounded_rectangle(pixels, x, y, x + key_width, y + key_height, 17, color)

    return pixels


def downsample(source: bytearray, size: int) -> bytes:
    if size == SIZE:
        return bytes(source)
    factor = SIZE // size
    output = bytearray(size * size * 3)
    sample_count = factor * factor
    for y in range(size):
        for x in range(size):
            sums = [0, 0, 0]
            for sy in range(y * factor, (y + 1) * factor):
                start = (sy * SIZE + x * factor) * 3
                end = start + factor * 3
                samples = source[start:end]
                for index in range(0, len(samples), 3):
                    sums[0] += samples[index]
                    sums[1] += samples[index + 1]
                    sums[2] += samples[index + 2]
            offset = (y * size + x) * 3
            output[offset:offset + 3] = bytes(round(value / sample_count) for value in sums)
    return bytes(output)


def write_png(path: Path, size: int, rgb: bytes) -> None:
    rows = b"".join(b"\0" + rgb[y * size * 3:(y + 1) * size * 3] for y in range(size))

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))

    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">2I5B", size, size, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(rows, 9))
        + chunk(b"IEND", b"")
    )
    path.write_bytes(png)


def main() -> None:
    OUTPUT.mkdir(parents=True, exist_ok=True)
    artwork = draw_icon()
    for size in (16, 32, 64, 128, 256, 512, 1024):
        write_png(OUTPUT / f"icon_{size}.png", size, downsample(artwork, size))


if __name__ == "__main__":
    main()
