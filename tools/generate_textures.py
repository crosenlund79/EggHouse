#!/usr/bin/env python3
"""Generate the packaged fallback textures (template_*.png).

Usage: python3 tools/generate_textures.py
Requires numpy and Pillow. Output: assets/graphics/template_egg_shell.png

The egg shell is mapped with u = angle around the long axis and v = height
(v = 0 at the pointed top, v = 1 at the blunt bottom). Noise is sampled on a
cylinder so the texture tiles seamlessly around the egg.
"""
import os

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "graphics")
W, H = 1024, 512
rng = np.random.default_rng(20261209)
PERM = rng.permutation(256)
PERM = np.concatenate([PERM, PERM])
GRAD = rng.normal(size=(256, 3))
GRAD /= np.linalg.norm(GRAD, axis=1, keepdims=True)


def fade(t):
    return t * t * t * (t * (t * 6 - 15) + 10)


def perlin3(x, y, z):
    xi, yi, zi = np.floor(x).astype(int), np.floor(y).astype(int), np.floor(z).astype(int)
    xf, yf, zf = x - xi, y - yi, z - zi
    xi, yi, zi = xi & 255, yi & 255, zi & 255
    u, v, w = fade(xf), fade(yf), fade(zf)

    def g(ix, iy, iz, dx, dy, dz):
        h = PERM[PERM[PERM[ix] + iy] + iz]
        gr = GRAD[h]
        return gr[..., 0] * dx + gr[..., 1] * dy + gr[..., 2] * dz

    n000 = g(xi, yi, zi, xf, yf, zf)
    n100 = g(xi + 1, yi, zi, xf - 1, yf, zf)
    n010 = g(xi, yi + 1, zi, xf, yf - 1, zf)
    n110 = g(xi + 1, yi + 1, zi, xf - 1, yf - 1, zf)
    n001 = g(xi, yi, zi + 1, xf, yf, zf - 1)
    n101 = g(xi + 1, yi, zi + 1, xf - 1, yf, zf - 1)
    n011 = g(xi, yi + 1, zi + 1, xf, yf - 1, zf - 1)
    n111 = g(xi + 1, yi + 1, zi + 1, xf - 1, yf - 1, zf - 1)
    x1 = n000 + u * (n100 - n000)
    x2 = n010 + u * (n110 - n010)
    x3 = n001 + u * (n101 - n001)
    x4 = n011 + u * (n111 - n011)
    y1 = x1 + v * (x2 - x1)
    y2 = x3 + v * (x4 - x3)
    return y1 + w * (y2 - y1)


def fbm(x, y, z, octaves=5):
    total = np.zeros_like(x)
    amp, freq = 0.5, 1.0
    for _ in range(octaves):
        total += amp * perlin3(x * freq + 17.1, y * freq - 3.7, z * freq + 9.3)
        amp *= 0.5
        freq *= 2.03
    return total


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def egg_shell():
    u = (np.arange(W) + 0.5) / W
    v = (np.arange(H) + 0.5) / H
    U, V = np.meshgrid(u, v)
    ang = U * 2 * np.pi
    R = 1.0
    X, Y, Z = np.cos(ang) * R, np.sin(ang) * R, V * 3.0

    cream = np.array([0.975, 0.935, 0.85])
    warm = np.array([0.95, 0.86, 0.74])
    teal = np.array([0.30, 0.66, 0.66])
    lav = np.array([0.60, 0.46, 0.84])
    plum = np.array([0.42, 0.28, 0.48])
    gold = np.array([0.93, 0.74, 0.35])

    base_n = fbm(X * 1.2, Y * 1.2, Z * 1.2, 4)
    col = cream[None, None, :] + (warm - cream)[None, None, :] * smooth(-0.2, 0.4, base_n)[..., None] * 0.6

    # swirling aurora bands spiralling around the shell
    warp = fbm(X * 1.6, Y * 1.6, Z * 1.6, 5)
    phase = V * 2 * np.pi * 2.3 + ang * 1.0 + warp * 4.0
    band = np.sin(phase)
    band_mask = smooth(0.35, 0.7, band) * smooth(0.02, 0.18, V) * (1 - smooth(0.92, 1.0, V) * 0.5)
    which = smooth(-0.15, 0.15, fbm(X * 0.8 + 5, Y * 0.8, Z * 0.8, 3))
    band_col = teal[None, None, :] * (1 - which[..., None]) + lav[None, None, :] * which[..., None]
    # soft inner edge highlight in the bands
    edge = smooth(0.35, 0.42, band) - smooth(0.42, 0.55, band)
    col = col * (1 - band_mask[..., None] * 0.92) + band_col * band_mask[..., None] * 0.92
    col = col + edge[..., None] * 0.06

    # speckles, denser toward the blunt end
    sp = perlin3(X * 14, Y * 14, Z * 14) + 0.5 * perlin3(X * 31, Y * 31, Z * 31)
    density = 0.25 + 0.4 * V
    speck = smooth(0.6 - density * 0.25, 0.66 - density * 0.25, sp)
    col = col * (1 - speck[..., None] * 0.75) + plum[None, None, :] * speck[..., None] * 0.75

    # tiny gold flecks
    fl = perlin3(X * 45, Y * 45, Z * 45)
    fleck = smooth(0.48, 0.52, fl) * (1 - band_mask)
    col = col * (1 - fleck[..., None] * 0.6) + gold[None, None, :] * fleck[..., None] * 0.6

    # paler, polished pointed top
    col = col + (1 - smooth(0.0, 0.25, V))[..., None] * 0.04
    img = (np.clip(col, 0, 1) * 255).astype(np.uint8)
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(img, "RGB").save(os.path.join(OUT, "template_egg_shell.png"))


if __name__ == "__main__":
    egg_shell()
    print("wrote", os.path.abspath(os.path.join(OUT, "template_egg_shell.png")))
