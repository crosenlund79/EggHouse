#!/usr/bin/env python3
"""Synthesize the Milestone-004 fallback sounds (template_*.ogg).

Usage: python3 tools/generate_audio_m004.py [name ...]
Same toolchain and conventions as tools/generate_audio_m002.py (whose
helpers it reuses): deterministic per-name seeds, mono 32 kHz Ogg Vorbis,
peak -3 dBFS. Placeholder quality: drop better files into custom/audio/.

Destination ambience loops (amb_woods, amb_hollow, amb_caverns,
amb_village), sparse one-shot accents played over them (amb_bird,
amb_leaves, amb_chime, amb_bloop, amb_drip, amb_echo, amb_village_bits),
discoveries (discovery, rare_find), quest_complete, reunion,
breeding_success, glowing-egg hum and chime (egg_glow, egg_chime),
villager chatter (npc_chatter) and the two wild critters.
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


def chirp(f0, f1, d, amp=1.0, tau=None):
    t = m2.t_axis(d)
    f = f0 + (f1 - f0) * (t / d)
    env = np.sin(np.pi * np.clip(t / d, 0, 1)) ** 1.5 if tau is None else np.exp(-t / tau)
    return m2.osc(f) * env * amp


def birdsong(base):
    """A short phrase of 3-6 warbling chirps."""
    x = np.zeros(m2.n_of(1.2))
    t = 0.0
    for _ in range(m2.rng.integers(3, 7)):
        d = m2.rng.uniform(0.05, 0.12)
        f0 = base * m2.rng.uniform(0.85, 1.2)
        f1 = f0 * m2.rng.uniform(0.7, 1.5)
        m2.place(x, chirp(f0, f1, d, m2.rng.uniform(0.4, 1.0)), t)
        t += d + m2.rng.uniform(0.02, 0.08)
        if t > 1.0:
            break
    return x


# ---------------------------------------------------------------- ambience loops
def amb_woods():
    d = 12.0
    # leafy hush, a soft breeze and a few far-away birds and a woodpecker
    hush = m2.bandpass(N(d), 300, 3500) * 0.12 + m2.lowpass(m2.brown(d), 400) * 0.3
    gust = 0.6 + 0.4 * np.sin(2 * np.pi * m2.t_axis(d) / d * 2) ** 2
    leaves = m2.grains(d, 90, 2500, 8500, 0.002, 0.01) * gust * 0.8
    x = m2.unit(hush) * 0.5 + m2.unit(leaves) * 0.25
    for _ in range(5):
        m2.place(x, m2.reverb(birdsong(m2.rng.uniform(2600, 4200)), 0.4, 0.4) * m2.rng.uniform(0.08, 0.16), m2.rng.uniform(0, d), wrap=True)
    st = m2.rng.uniform(2, d - 2)
    for i in range(7):  # distant woodpecker
        m2.place(x, m2.modal([1100, 2300], [0.6, 0.2], [0.012, 0.006], 0.05) * 0.06, st + i * 0.07, wrap=True)
    m2.write("amb_woods", m2.seamless(x, 1.0), loop=True)


def amb_hollow():
    d = 12.0
    # a soft magical drone with slow shimmering and the odd bloop of a puffcap
    t = m2.t_axis(d)
    x = np.zeros(len(t))
    for f, a in ((110.0, 0.5), (165.0, 0.3), (220.0, 0.2), (277.2, 0.12)):
        x += a * np.sin(2 * np.pi * f * t + m2.rng.uniform(0, 6)) * (0.7 + 0.3 * np.sin(2 * np.pi * t / d * m2.rng.integers(1, 4)))
    x = m2.lowpass(x, 900) * 0.4
    shimmer = m2.grains(d, 30, 4000, 10000, 0.004, 0.02) * 0.25
    x += m2.unit(shimmer) * 0.12
    for _ in range(8):
        f = m2.rng.uniform(1200, 2600)
        m2.place(x, m2.bubble(f, 0.09, 1.2, 0.03) * m2.rng.uniform(0.04, 0.1), m2.rng.uniform(0, d), wrap=True)
    x += m2.unit(m2.lowpass(m2.brown(d), 300)) * 0.15
    x = m2.loop_filter(x, lambda y: m2.reverb(y, 0.8, 0.3)[: len(y)])
    m2.write("amb_hollow", m2.seamless(x, 1.2), loop=True)


def amb_caverns():
    d = 12.0
    # deep cave air, faint crystal singing and slow drips with long echoes
    t = m2.t_axis(d)
    air = m2.lowpass(m2.brown(d), 220) * 0.7 + m2.bandpass(N(d), 150, 600) * 0.05
    x = m2.unit(air) * 0.45
    for f in (880.0, 1318.5, 1760.0):
        x += 0.03 * np.sin(2 * np.pi * f * t) * (0.5 + 0.5 * np.sin(2 * np.pi * t / d * m2.rng.integers(1, 3) + m2.rng.uniform(0, 6)))
    drips = np.zeros(len(t))
    for _ in range(9):
        f = m2.rng.uniform(1400, 2400)
        m2.place(drips, m2.bubble(f, 0.05, 0.9, 0.012) * m2.rng.uniform(0.15, 0.35), m2.rng.uniform(0, d), wrap=True)
    x += m2.loop_filter(drips, lambda y: m2.reverb(y, 1.2, 0.55)[: len(y)])
    m2.write("amb_caverns", m2.seamless(x, 1.2), loop=True)


def amb_village():
    d = 12.0
    # a gentle murmur of market chatter, a cart rolling by, birds, a far bell
    murmur = m2.svf_bp(N(d) * 0.4, 300 + 200 * m2.smooth(m2.rng.standard_normal(m2.n_of(d)), 0.3), 2.5)
    x = m2.unit(murmur) * 0.25 + m2.unit(m2.lowpass(m2.brown(d), 300)) * 0.2
    st = m2.rng.uniform(1, d - 4)
    for i in range(18):  # cart wheels on cobbles
        m2.place(x, m2.thump(m2.rng.uniform(120, 180), 0.06, 0.015, drop=0.3) * 0.06 * np.sin(np.pi * i / 18), st + i * 0.13, wrap=True)
    for _ in range(3):
        m2.place(x, m2.reverb(birdsong(m2.rng.uniform(3000, 4400)), 0.3, 0.3) * 0.08, m2.rng.uniform(0, d), wrap=True)
    m2.place(x, m2.reverb(m2.bell_tone(m2.midi(72), 3.0, 1.0, m2.GLOCK), 0.9, 0.5) * 0.05, m2.rng.uniform(0, d), wrap=True)
    m2.write("amb_village", m2.seamless(x, 1.0), loop=True)


# ---------------------------------------------------------------- one-shot accents
def amb_bird():
    x = m2.reverb(birdsong(m2.rng.uniform(2800, 3800)), 0.4, 0.35)
    m2.write("amb_bird", x, fade_out=0.2)


def amb_leaves():
    d = 1.6
    env = lambda st: float(np.sin(np.pi * min(1.0, st / d)) ** 2)
    m2.write("amb_leaves", m2.grains(d, 500, 2000, 9000, 0.002, 0.012, amp_fn=env), fade_out=0.3)


def amb_chime():
    d = 2.4
    x = np.zeros(m2.n_of(d))
    for i, m in enumerate((88, 91, 95, 93)):
        m2.place(x, m2.bell_tone(m2.midi(m), 1.6, 0.6, m2.GLOCK) * (0.7 - 0.1 * i), i * 0.13 + m2.rng.uniform(0, 0.03))
    m2.write("amb_chime", m2.reverb(x, 0.8, 0.45), fade_out=0.4)


def amb_bloop():
    d = 0.8
    x = np.zeros(m2.n_of(d))
    for i in range(3):
        m2.place(x, m2.bubble(m2.rng.uniform(500, 900) * (1 + 0.3 * i), 0.12, 1.6, 0.04) * (1 - 0.2 * i), i * 0.11)
    m2.write("amb_bloop", m2.reverb(x, 0.3, 0.3), fade_out=0.2)


def amb_drip():
    x = m2.bubble(m2.rng.uniform(1600, 2200), 0.06, 0.8, 0.012)
    x = np.concatenate([x, np.zeros(m2.n_of(1.5))])
    m2.write("amb_drip", m2.reverb(x, 1.1, 0.6), fade_out=0.5)


def amb_echo():
    d = 3.0
    x = np.zeros(m2.n_of(d))
    m2.place(x, m2.modal([520, 1310, 2140], [0.6, 0.3, 0.15], [0.05, 0.03, 0.02], 0.2), 0.0)  # a pebble clicks
    for i in range(1, 5):
        m2.place(x, m2.lowpass(m2.modal([520, 1310], [0.6, 0.3], [0.05, 0.03], 0.2), 2400 - 350 * i) * 0.45 ** i, i * 0.32)
    m2.write("amb_echo", m2.reverb(x, 1.0, 0.5), fade_out=0.5)


def amb_village_bits():
    d = 1.4
    x = np.zeros(m2.n_of(d))
    for st in (0.0, 0.35):  # a door creak and knock
        m2.place(x, m2.thump(210, 0.1, 0.03, drop=0.4) * 0.6, st)
    m2.place(x, m2.svf_bp(N(0.5) * 0.3, np.linspace(500, 900, m2.n_of(0.5)), 6.0) * m2.hump(m2.n_of(0.5), 2), 0.6)
    m2.write("amb_village_bits", m2.reverb(x, 0.3, 0.25), fade_out=0.2)


# ---------------------------------------------------------------- discoveries and moments
def discovery():
    d = 1.2
    x = np.zeros(m2.n_of(d))
    rust = m2.grains(0.35, 700, 1500, 7000, 0.002, 0.01)  # rummaging
    m2.place(x, rust * 0.6, 0.0)
    for i, m in enumerate((84, 88, 91)):
        m2.place(x, m2.bell_tone(m2.midi(m), 0.8, 0.35, m2.GLOCK) * 0.5, 0.3 + i * 0.07)
    m2.write("discovery", m2.reverb(x, 0.3, 0.25), fade_out=0.25)


def rare_find():
    d = 3.0
    x = np.zeros(m2.n_of(d))
    t = m2.t_axis(d)
    swell = m2.lowpass(N(d), 3000) * np.clip(t / 0.6, 0, 1) * np.exp(-np.maximum(0, t - 0.6) / 0.25) * 0.15
    x += swell
    for i, m in enumerate((79, 83, 86, 91, 95, 98)):  # rising sparkle arpeggio
        m2.place(x, m2.bell_tone(m2.midi(m), 1.5, 0.6, m2.GLOCK) * (0.5 + 0.05 * i), 0.55 + i * 0.08)
    for m in (79, 86, 91):  # shimmering chord
        m2.place(x, m2.pad_note(m2.midi(m), 1.6, 0.18), 1.0)
    x += m2.grains(d, 60, 6000, 12000, 0.001, 0.003, t0=0.6) * 0.3
    m2.write("rare_find", m2.reverb(x, 0.6, 0.35), fade_out=0.5)


def quest_complete():
    d = 2.6
    x = np.zeros(m2.n_of(d))
    for i, m in enumerate((72, 76, 79, 84)):
        m2.place(x, m2.pluck(m2.midi(m), 0.9, 0.45, 1.3, 2800) * 0.7, i * 0.12)
    for m in (72, 76, 79, 84):
        m2.place(x, m2.bell_tone(m2.midi(m + 12), 1.4, 0.6, m2.GLOCK) * 0.18, 0.6)
    m2.write("quest_complete", m2.reverb(x, 0.4, 0.25), fade_out=0.4)


def reunion():
    d = 4.0
    x = np.zeros(m2.n_of(d))
    melody = [(0.0, 76, 0.5), (0.45, 79, 0.5), (0.9, 84, 0.9), (1.75, 83, 0.4), (2.1, 84, 1.4)]
    for st, m, dur in melody:
        m2.place(x, m2.music_box(m2.midi(m), 0.5), st)
    for m in (60, 64, 67):
        m2.place(x, m2.pad_note(m2.midi(m), 3.4, 0.12), 0.2)
    m2.write("reunion", m2.reverb(x, 0.7, 0.35), fade_out=0.6)


def breeding_success():
    d = 3.4
    x = np.zeros(m2.n_of(d))
    for i in range(6):  # playful bouncy boops, two voices answering each other
        f = m2.midi(72 + (4 if i % 2 else 0) + i)
        m2.place(x, m2.bubble(f, 0.1, 0.8, 0.05) * 0.4, i * 0.16)
    for i, m in enumerate((84, 88, 91, 96)):
        m2.place(x, m2.celesta(m2.midi(m), 0.5), 1.1 + i * 0.1)
    for m in (72, 76, 79):
        m2.place(x, m2.pad_note(m2.midi(m), 2.0, 0.12), 1.2)
    x += m2.grains(d, 40, 6000, 12000, 0.001, 0.003, t0=1.1) * 0.25
    m2.write("breeding_success", m2.reverb(x, 0.6, 0.3), fade_out=0.5)


def egg_glow():
    d = 6.0
    # a soft, warm hum with a slow tremolo: a glowing egg breathing
    t = m2.t_axis(d)
    trem = 0.75 + 0.25 * np.sin(2 * np.pi * t * 2 / d)
    x = np.zeros(len(t))
    for f, a in ((220.0, 0.5), (330.0, 0.25), (440.0, 0.15), (660.0, 0.06)):
        x += a * np.sin(2 * np.pi * f * t)
    x = x * trem + m2.bandpass(N(d), 2000, 6000) * 0.01
    m2.write("egg_glow", m2.loop_filter(x, lambda y: m2.lowpass(y, 1600)), loop=True)


def egg_chime():
    d = 1.8
    x = np.zeros(m2.n_of(d))
    for i, m in enumerate((91, 95, 98)):
        m2.place(x, m2.bell_tone(m2.midi(m), 1.2, 0.5, m2.GLOCK) * (0.6 - 0.12 * i), i * 0.09)
    x += m2.grains(d, 50, 7000, 12000, 0.001, 0.003) * 0.15
    m2.write("egg_chime", m2.reverb(x, 0.6, 0.4), fade_out=0.4)


def npc_chatter():
    """Simlish-like murmured syllables (no real words)."""
    d = 1.2
    x = np.zeros(m2.n_of(d))
    t = 0.0
    base = m2.rng.uniform(170, 220)
    while t < 0.95:
        sd = m2.rng.uniform(0.06, 0.13)
        f = base * m2.rng.uniform(0.85, 1.35)
        tt = m2.t_axis(sd)
        src = np.zeros(len(tt))
        for k in range(1, 14):
            src += k ** -1.2 * np.sin(2 * np.pi * k * f * (1 + 0.1 * tt / sd) * tt)
        formant = m2.svf_bp(src, np.full(len(tt), m2.rng.choice([500, 700, 900, 1200])), 3.0)
        m2.place(x, formant * m2.hump(len(tt), 1.5), t)
        t += sd + m2.rng.uniform(0.01, 0.05)
    m2.write("npc_chatter", m2.reverb(x, 0.2, 0.15), fade_out=0.15)


def critter_bristlepuff():
    d = 0.9
    x = np.zeros(m2.n_of(d))
    for i in range(3):  # snuffly squeaks
        m2.place(x, m2.bandpass(N(0.05), 2000, 6000) * m2.hump(m2.n_of(0.05), 2) * 0.4, i * 0.12)
        m2.place(x, chirp(1500, 2100, 0.07, 0.6), i * 0.12 + 0.03)
    m2.write("critter_bristlepuff", x, fade_out=0.15)


def critter_lumikin():
    d = 1.2
    x = np.zeros(m2.n_of(d))
    m2.place(x, chirp(900, 1700, 0.25, 0.7), 0.0)  # a soft trill
    m2.place(x, chirp(1700, 1200, 0.3, 0.5), 0.28)
    for i in range(3):
        m2.place(x, m2.bell_tone(m2.midi(96 + i * 2), 0.6, 0.25) * 0.15, 0.2 + i * 0.1)
    m2.write("critter_lumikin", m2.reverb(x, 0.5, 0.35), fade_out=0.3)


JOBS = {f.__name__: f for f in (amb_woods, amb_hollow, amb_caverns, amb_village, amb_bird, amb_leaves, amb_chime,
                                amb_bloop, amb_drip, amb_echo, amb_village_bits, discovery, rare_find, quest_complete,
                                reunion, breeding_success, egg_glow, egg_chime, npc_chatter, critter_bristlepuff,
                                critter_lumikin)}

if __name__ == "__main__":
    for name in sys.argv[1:] or list(JOBS):
        m2.reseed(name)
        JOBS[name]()
