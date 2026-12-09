#!/usr/bin/env python3
"""Synthesize the packaged fallback sounds (template_*.ogg).

Usage: python3 tools/generate_audio.py
Requires numpy, scipy and ffmpeg (libvorbis). Every sound is generated
procedurally and deterministically; loops are made seamless by wrapping
events around the loop point and cross-fading noise beds.
"""
import os
import subprocess
import tempfile
import wave

import numpy as np
from scipy import signal

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(7)


def t_axis(sec):
    return np.arange(int(sec * SR)) / SR


def noise(sec):
    return rng.standard_normal(int(sec * SR))


def bandpass(x, lo, hi, order=2):
    sos = signal.butter(order, [lo, hi], btype="band", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def lowpass(x, f, order=2):
    sos = signal.butter(order, f, btype="low", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def highpass(x, f, order=2):
    sos = signal.butter(order, f, btype="high", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def env_ad(n, attack, decay_tau):
    t = np.arange(n) / SR
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    return a * np.exp(-np.maximum(t - attack, 0) / decay_tau)


def brown(sec):
    x = np.cumsum(noise(sec))
    x = highpass(x, 20)
    return x / (np.max(np.abs(x)) + 1e-9)


def place(buf, ev, start, wrap=True):
    n = len(buf)
    for i in range(len(ev)):
        j = start + i
        if j >= n:
            if not wrap:
                break
            j %= n
        buf[j] += ev[i]


def seamless(x, fade_sec=0.5):
    """Cross-fade the tail into the head so the clip loops cleanly."""
    f = int(fade_sec * SR)
    head = x[:f].copy()
    tail = x[-f:]
    ramp = np.linspace(0, 1, f)
    x = x[:-f].copy()
    x[:f] = head * ramp + tail * (1 - ramp)
    return x


def normalize(x, peak=0.8):
    return x / (np.max(np.abs(x)) + 1e-9) * peak


def write(name, x, peak=0.8):
    x = normalize(x, peak)
    os.makedirs(OUT, exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        path = tmp.name
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes())
    dst = os.path.join(OUT, f"template_{name}.ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-c:a", "libvorbis", "-q:a", "5", dst], check=True)
    os.remove(path)
    print("wrote", dst)


# ---------------------------------------------------------------- sounds
def chirp(f0, f1, dur, vib=0.0):
    t = t_axis(dur)
    f = np.linspace(f0, f1, len(t)) + vib * np.sin(2 * np.pi * 38 * t) * f0 * 0.05
    ph = 2 * np.pi * np.cumsum(f) / SR
    e = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.5
    return np.sin(ph) * e + 0.15 * np.sin(2 * ph) * e


def ambience_birds():
    L = 26.0
    buf = np.zeros(int(L * SR))
    # quiet airy bed
    bed = bandpass(noise(L + 1), 300, 3000) * 0.012
    buf += seamless(bed, 1.0)[: len(buf)]
    # a few distinct "species"
    for _ in range(14):  # quick twitter phrases
        start = rng.uniform(0, L)
        f = rng.uniform(3000, 5200)
        phrase = np.zeros(int(1.2 * SR))
        pos = 0
        for _ in range(rng.integers(3, 7)):
            d = rng.uniform(0.04, 0.09)
            ev = chirp(f * rng.uniform(0.95, 1.05), f * rng.uniform(0.7, 1.25), d)
            place(phrase, ev, pos, wrap=False)
            pos += int((d + rng.uniform(0.03, 0.08)) * SR)
        place(buf, phrase * rng.uniform(0.15, 0.35), int(start * SR))
    for _ in range(6):  # warbling song
        start = rng.uniform(0, L)
        d = rng.uniform(0.6, 1.2)
        t = t_axis(d)
        f = rng.uniform(2200, 3200) + 500 * np.sin(2 * np.pi * rng.uniform(6, 11) * t)
        ev = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t / d) ** 2
        place(buf, ev * rng.uniform(0.08, 0.16), int(start * SR))
    for _ in range(4):  # distant two-note call
        start = rng.uniform(0, L)
        f = rng.uniform(900, 1200)
        ev = np.concatenate([chirp(f, f * 0.98, 0.22), np.zeros(int(0.12 * SR)), chirp(f * 0.8, f * 0.78, 0.3)])
        place(buf, lowpass(ev, 2500) * 0.07, int(start * SR))
    write("ambience_birds", buf, 0.55)


def ambience_wind():
    L = 22.0
    x = bandpass(noise(L + 1), 80, 900, 2) + 0.4 * lowpass(brown(L + 1), 300)
    t = t_axis(L + 1)
    mod = 0.55 + 0.3 * np.sin(2 * np.pi * t / 7.3) + 0.15 * np.sin(2 * np.pi * t / 3.1 + 1)
    whistle = bandpass(noise(L + 1), 700, 1400, 3) * np.clip(np.sin(2 * np.pi * t / 11.0), 0, 1) ** 3 * 0.3
    x = (x * mod + whistle)
    write("ambience_wind", seamless(x, 1.5), 0.6)


def footstep(kind):
    d = 0.22
    n = int(d * SR)
    if kind == "grass":
        x = bandpass(noise(d), 900, 5500) * env_ad(n, 0.006, 0.045)
        x += bandpass(noise(d), 2500, 7000) * env_ad(n, 0.02, 0.03) * 0.5
        x += lowpass(noise(d), 200) * env_ad(n, 0.002, 0.02) * 1.5
    else:
        x = lowpass(noise(d), 600) * env_ad(n, 0.002, 0.03) * 2.0
        grit = bandpass(noise(d), 2500, 8000) * env_ad(n, 0.005, 0.04)
        x += grit * (rng.random(n) > 0.6) * 1.4
    write(f"footstep_{kind}", x, 0.7)


def egg_roll():
    L = 2.4
    t = t_axis(L + 0.4)
    rumble = lowpass(brown(L + 0.4), 160) * 1.2
    crunch = bandpass(noise(L + 0.4), 800, 3000) * (rng.random(len(t)) > 0.985) * 0.6
    crunch = lowpass(crunch, 3000)
    bump = np.zeros(len(t))
    for i in range(4):
        st = int((i * 0.6 + 0.1) * SR)
        e = env_ad(int(0.15 * SR), 0.01, 0.05) * np.sin(2 * np.pi * 75 * t_axis(0.15))
        place(bump, e * 0.6, st, wrap=False)
    x = rumble + crunch + bump
    write("egg_roll", seamless(x, 0.4), 0.7)


def thump(f, d, decay):
    t = t_axis(d)
    pitch = f * (1 + 0.6 * np.exp(-t / 0.02))
    ph = 2 * np.pi * np.cumsum(pitch) / SR
    return np.sin(ph) * env_ad(len(t), 0.003, decay)


def egg_thud():
    d = 0.6
    x = thump(68, d, 0.12) + lowpass(noise(d), 400) * env_ad(int(d * SR), 0.002, 0.03) * 0.8
    write("egg_thud", x, 0.8)


def knock(f, d=0.25):
    n = int(d * SR)
    e = env_ad(n, 0.001, 0.035)
    x = bandpass(noise(d), f * 0.7, f * 1.4, 2) * e * 2 + np.sin(2 * np.pi * f * t_axis(d)) * e
    return lowpass(x, 1400)


def egg_knock():
    buf = np.zeros(int(1.4 * SR))
    for i, (st, f) in enumerate([(0.05, 520), (0.27, 480), (0.62, 560)]):
        place(buf, knock(f) * (1.0 if i < 2 else 0.6), int(st * SR), wrap=False)
    # tiny resonant hum after the knocks
    t = t_axis(1.4)
    hum = np.sin(2 * np.pi * 180 * t) * np.exp(-np.abs(t - 0.9) / 0.25) * 0.08
    write("egg_knock", buf + hum, 0.75)


def egg_wobble():
    buf = np.zeros(int(1.3 * SR))
    for st, f in [(0.0, 300), (0.38, 270), (0.7, 310), (0.95, 290)]:
        place(buf, lowpass(knock(f, 0.3), 900) * 0.8 + thump(90, 0.3, 0.05) * 0.4, int(st * SR), wrap=False)
    write("egg_wobble", buf, 0.6)


def egg_murmur():
    d = 3.2
    t = t_axis(d)
    swell = np.sin(np.pi * np.clip(t / d, 0, 1)) ** 2
    x = np.zeros(len(t))
    for f, a in [(110, 1.0), (165, 0.5), (220, 0.35), (138.6, 0.4)]:
        vib = 1 + 0.012 * np.sin(2 * np.pi * 4.5 * t + f)
        x += a * np.sin(2 * np.pi * np.cumsum(f * vib) / SR)
    x = lowpass(x, 700) * swell
    # shimmer: soft glassy glints
    for _ in range(9):
        st = rng.uniform(0.4, 2.6)
        f = rng.choice([880, 1046.5, 1318.5, 1568])
        g = np.sin(2 * np.pi * f * t_axis(0.8)) * env_ad(int(0.8 * SR), 0.01, 0.25) * 0.08
        place(x, g, int(st * SR), wrap=False)
    write("egg_murmur", x, 0.6)


def egg_heartbeat():
    buf = np.zeros(int(2.6 * SR))
    for beat in range(3):
        st = 0.1 + beat * 0.85
        place(buf, thump(52, 0.35, 0.07), int(st * SR), wrap=False)
        place(buf, thump(46, 0.35, 0.09) * 0.7, int((st + 0.22) * SR), wrap=False)
    buf = lowpass(buf, 250)
    write("egg_heartbeat", buf, 0.85)


def splash():
    d = 1.6
    n = int(d * SR)
    t = t_axis(d)
    body = bandpass(noise(d), 300, 4000) * env_ad(n, 0.005, 0.18)
    hiss = bandpass(noise(d), 3000, 9000) * env_ad(n, 0.01, 0.3) * 0.4
    plop = thump(140, d, 0.06) * 0.8
    x = body + hiss + plop
    for _ in range(24):  # droplets
        st = rng.uniform(0.08, 1.2)
        f = rng.uniform(900, 2600)
        dd = 0.06
        tt = t_axis(dd)
        ev = np.sin(2 * np.pi * np.cumsum(f * (1 + 2.5 * tt / dd)) / SR) * env_ad(len(tt), 0.002, 0.015)
        place(x, ev * rng.uniform(0.1, 0.3), int(st * SR), wrap=False)
    write("splash", x, 0.8)


def water_lapping():
    L = 9.0
    t = t_axis(L + 1)
    lap = bandpass(noise(L + 1), 200, 1500) * (0.5 + 0.5 * np.sin(2 * np.pi * t / 2.3) ** 2)
    lap += lowpass(noise(L + 1), 300) * 0.5
    lap = seamless(lap, 1.0)
    buf = lap * 0.35
    for _ in range(11):  # ice clinks
        st = rng.uniform(0, L)
        f = rng.uniform(2200, 4200)
        dd = 0.5
        ev = (np.sin(2 * np.pi * f * t_axis(dd)) + 0.5 * np.sin(2 * np.pi * f * 2.76 * t_axis(dd))) * env_ad(int(dd * SR), 0.001, 0.06)
        place(buf, ev * rng.uniform(0.05, 0.15), int(st * SR))
    write("water_lapping", buf, 0.6)


def greenhouse_warmth():
    L = 12.0
    t = t_axis(L + 1)
    warm = lowpass(noise(L + 1), 180) * 0.3 + np.sin(2 * np.pi * 100 * t) * 0.02
    warm = seamless(warm, 1.0)
    buf = warm.copy()
    for _ in range(3):  # a lazy bee drifting past
        st = rng.uniform(0, L)
        d = rng.uniform(1.5, 3.0)
        tt = t_axis(d)
        f = 210 + 15 * np.sin(2 * np.pi * 0.7 * tt) + rng.uniform(-10, 10)
        saw = signal.sawtooth(2 * np.pi * np.cumsum(f) / SR)
        ev = bandpass(saw, 180, 2000) * np.sin(np.pi * tt / d) ** 2 * (0.8 + 0.2 * np.sin(2 * np.pi * 9 * tt))
        place(buf, ev * 0.06, int(st * SR))
    for _ in range(40):  # stove ticks
        st = rng.uniform(0, L)
        ev = bandpass(noise(0.03), 1500, 6000) * env_ad(int(0.03 * SR), 0.0005, 0.006)
        place(buf, ev * rng.uniform(0.05, 0.2), int(st * SR))
    write("greenhouse_warmth", buf, 0.5)


def hearth_crackle():
    L = 8.0
    buf = seamless(lowpass(noise(L + 1), 250) * 0.15, 1.0)
    for _ in range(120):
        st = rng.uniform(0, L)
        dd = rng.uniform(0.005, 0.03)
        ev = bandpass(noise(dd + 0.01), 1000, 7000) * env_ad(int((dd + 0.01) * SR), 0.0005, dd * 0.4)
        place(buf, ev * rng.uniform(0.1, 0.6), int(st * SR))
    write("hearth_crackle", buf, 0.5)


def nest_rustle():
    d = 1.0
    n = int(d * SR)
    x = np.zeros(n)
    for _ in range(30):
        st = rng.uniform(0, 0.7)
        dd = rng.uniform(0.02, 0.08)
        ev = bandpass(noise(dd), 1500, 7000) * env_ad(int(dd * SR), 0.003, dd * 0.3)
        place(x, ev * rng.uniform(0.2, 1.0), int(st * SR), wrap=False)
    x += lowpass(noise(d), 400) * env_ad(n, 0.02, 0.2) * 0.3
    write("nest_rustle", x, 0.6)


if __name__ == "__main__":
    ambience_birds()
    ambience_wind()
    footstep("grass")
    footstep("path")
    egg_roll()
    egg_thud()
    egg_knock()
    egg_wobble()
    egg_murmur()
    egg_heartbeat()
    splash()
    water_lapping()
    greenhouse_warmth()
    hearth_crackle()
    nest_rustle()
