#!/usr/bin/env python3
"""Synthesize the Milestone-003 fallback sounds (template_*.ogg).

Usage: python3 tools/generate_audio_m003.py [name ...]
Same toolchain and conventions as tools/generate_audio_m002.py (whose
helpers it reuses): deterministic per-name seeds, mono 32 kHz Ogg Vorbis,
peak -3 dBFS. Placeholder quality: drop better files into custom/audio/.
"""
import importlib.util
import os
import sys

import numpy as np

_here = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location("m2", os.path.join(_here, "generate_audio_m002.py"))
m2 = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(m2)
SR = m2.SR


def N(sec):
    return m2.noise(sec)


# ---------------------------------------------------------------- weather loops
def weather_rain():
    d = 9.0
    # steady hiss of distant rain plus individual drops on leaves and wood
    hiss = m2.bandpass(N(d), 900, 7000) * 0.35 + m2.lowpass(m2.brown(d), 500) * 0.25
    drops = m2.grains(d, 260, 1500, 7500, 0.0008, 0.004) * 1.2
    plinks = np.zeros(m2.n_of(d))
    for _ in range(70):
        f = m2.rng.uniform(1800, 4200)
        m2.place(plinks, m2.bubble(f, 0.035, 0.6, 0.008) * m2.rng.uniform(0.05, 0.18), m2.rng.uniform(0, d), wrap=True)
    x = m2.unit(hiss) + 0.8 * m2.unit(drops) + plinks
    m2.write("weather_rain", m2.seamless(x, 0.8), loop=True)


def weather_wind():
    d = 10.0
    n = m2.n_of(d)
    gust = m2.smooth(m2.rng.standard_normal(n), 1.2)
    gust = 0.55 + 0.45 * gust / (np.max(np.abs(gust)) + 1e-9)
    fc = 250 + 500 * gust
    x = m2.svf_bp(m2.brown(d) * 0.6 + N(d) * 0.05, fc, 1.6) * gust
    leaves = m2.grains(d, 120, 2500, 8000, 0.002, 0.012, amp_fn=lambda t: float(gust[min(n - 1, int(t * SR))]) ** 2)
    x = m2.unit(x) + 0.35 * m2.unit(leaves)
    m2.write("weather_wind", m2.seamless(x, 1.0), loop=True)


# ---------------------------------------------------------------- playground
def toy_post():
    d = 1.6
    x = np.zeros(m2.n_of(d))
    t = 0.05
    for i in range(7):
        g = m2.rng.uniform(0.07, 0.12)
        s = m2.bandpass(N(g), 1800, 6500) * m2.hump(m2.n_of(g), 1.2)
        s += m2.modal([310, 620], [0.25, 0.1], [0.02, 0.01], g)  # wood body
        m2.place(x, s * m2.rng.uniform(0.6, 1.0), t)
        t += g + m2.rng.uniform(0.04, 0.1)
    m2.write("toy_post", m2.reverb(x, 0.15, 0.12), fade_out=0.1)


def toy_tunnel():
    d = 1.8
    env = lambda st: float(np.sin(np.pi * min(1.0, st / d)) ** 1.5)
    crinkle = m2.grains(d, 900, 2500, 9000, 0.0005, 0.003, amp_fn=env)
    x = m2.unit(crinkle) * 0.7
    t = 0.15
    while t < d - 0.2:
        m2.place(x, m2.thump(170, 0.08, 0.02, drop=0.4) * 0.5 * env(t), t)
        t += m2.rng.uniform(0.09, 0.13)
    m2.write("toy_tunnel", x, fade_out=0.15)


def toy_swing():
    d = 2.6
    x = np.zeros(m2.n_of(d))
    for st in (0.1, 1.35):
        cd = 0.55
        f = m2.curve([(0, 420), (0.6, 520), (1, 470)], m2.n_of(cd))
        tone = np.sign(m2.osc(f)) * 0.3 + m2.osc(f * 2.01) * 0.2
        rub = tone * (0.6 + 0.4 * np.abs(m2.smooth(m2.rng.standard_normal(m2.n_of(cd)), 0.004)))
        m2.place(x, m2.bandpass(rub, 300, 3000) * m2.hump(m2.n_of(cd), 1.5), st)
    m2.write("toy_swing", m2.reverb(x, 0.2, 0.15), fade_out=0.2)


# ---------------------------------------------------------------- economy and UI
def purchase():
    d = 1.3
    x = np.zeros(m2.n_of(d))
    for i, st in enumerate((0.0, 0.07, 0.16)):  # acorns clinking into the pouch
        f = m2.rng.uniform(1700, 2400)
        m2.place(x, m2.modal([f, f * 2.3, f * 3.9], [0.5, 0.25, 0.1], [0.05, 0.03, 0.02], 0.15), st)
    for i, m in enumerate((84, 88, 91)):  # bright little chime
        m2.place(x, m2.bell_tone(m2.midi(m), 0.9, 0.5) * 0.45, 0.28 + i * 0.07)
    m2.write("purchase", m2.reverb(x, 0.25, 0.2), fade_out=0.25)


def upgrade():
    d = 2.4
    x = np.zeros(m2.n_of(d))
    for st in (0.0, 0.22):  # two hammer taps on wood
        m2.place(x, m2.thump(190, 0.12, 0.03, drop=0.8) + m2.modal([780, 1450], [0.35, 0.15], [0.04, 0.02], 0.12), st)
    for i, m in enumerate((72, 76, 79, 84, 88)):  # warm marimba flourish
        m2.place(x, m2.pluck(m2.midi(m), 0.8, 0.35, 1.2, 2600) * (0.55 + 0.08 * i), 0.5 + i * 0.09)
    m2.write("upgrade", m2.reverb(x, 0.35, 0.22), fade_out=0.3)


def page_turn():
    d = 0.7
    n = m2.n_of(d)
    fc = m2.curve([(0, 900), (0.5, 2600), (1, 1400)], n)
    x = m2.svf_bp(N(d), fc, 1.2) * m2.hump(n, 1.6)
    m2.place(x, m2.thump(260, 0.06, 0.012, drop=0.2) * 0.3, 0.52)  # page settles
    m2.write("page_turn", x, fade_out=0.08)


# ---------------------------------------------------------------- creature behaviour
def mischief():
    d = 1.5
    x = np.zeros(m2.n_of(d))
    notes = [(0.0, 67), (0.16, 69), (0.32, 67), (0.48, 70), (0.7, 74), (0.95, 71)]
    for st, m in notes:  # tiptoeing pizzicato
        m2.place(x, m2.pluck(m2.midi(m - 12), 0.35, 0.12, 1.8, 2200) * 0.8, st)
    m2.write("mischief", m2.reverb(x, 0.25, 0.2), fade_out=0.2)


def learned():
    d = 1.1
    x = np.zeros(m2.n_of(d))
    for i, m in enumerate((88, 91, 95, 100)):  # ascending sparkle
        m2.place(x, m2.bell_tone(m2.midi(m), 0.7, 0.35) * (0.6 - 0.08 * i), i * 0.06)
    x += m2.grains(d, 50, 5000, 11000, 0.001, 0.003) * 0.2
    m2.write("learned", m2.reverb(x, 0.3, 0.25), fade_out=0.3)


JOBS = {f.__name__: f for f in (weather_rain, weather_wind, toy_post, toy_tunnel, toy_swing,
                                purchase, upgrade, page_turn, mischief, learned)}

if __name__ == "__main__":
    for name in sys.argv[1:] or list(JOBS):
        m2.reseed(name)
        JOBS[name]()
