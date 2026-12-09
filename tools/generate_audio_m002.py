#!/usr/bin/env python3
"""Synthesize the Milestone-002 fallback sounds and farewell music (template_*.ogg).

Usage: python3 tools/generate_audio_m002.py [name ...]
Requires numpy, scipy and ffmpeg (libvorbis). Everything is generated
procedurally and deterministically: every sound gets its own random seed
derived from its name, so re-running (or generating a subset) gives the
same files. Output: mono 32 kHz Ogg Vorbis, peak-normalized to -3 dBFS.
Does not touch the Pilot-001 sounds made by tools/generate_audio.py.
"""
import os
import subprocess
import sys
import tempfile
import wave
import zlib

import numpy as np
from scipy import signal

SR = 32000
PEAK = 10 ** (-3 / 20)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
rng = np.random.default_rng(0)


def reseed(name):
    global rng
    rng = np.random.default_rng(zlib.crc32(name.encode()))


# ---------------------------------------------------------------- helpers
def n_of(sec):
    return max(1, int(round(sec * SR)))


def t_axis(sec):
    return np.arange(n_of(sec)) / SR


def noise(sec):
    return rng.standard_normal(n_of(sec))


def _clampf(f):
    return float(np.clip(f, 10, SR * 0.45))


def bandpass(x, lo, hi, order=2):
    sos = signal.butter(order, [_clampf(lo), _clampf(hi)], btype="band", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def lowpass(x, f, order=2):
    sos = signal.butter(order, _clampf(f), btype="low", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def highpass(x, f, order=2):
    sos = signal.butter(order, _clampf(f), btype="high", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def unit(x):
    """Scale so the peak is about 1 (robust to a few outliers)."""
    p = np.percentile(np.abs(x), 99.9) if len(x) > 100 else np.max(np.abs(x))
    return x / (p + 1e-9)


def env_ad(n, attack, decay_tau):
    t = np.arange(n) / SR
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    return a * np.exp(-np.maximum(t - attack, 0) / decay_tau)


def ar_env(n, att, rel):
    """Raised-cosine attack/release envelope, flat in between."""
    e = np.ones(n)
    a = min(n, int(att * SR))
    r = min(n, int(rel * SR))
    if a > 0:
        e[:a] = 0.5 - 0.5 * np.cos(np.pi * np.arange(a) / a)
    if r > 0:
        e[n - r:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(r) / r)
    return e


def hump(n, power=2.0):
    return np.sin(np.pi * np.linspace(0, 1, n)) ** power


def place(buf, ev, start_sec, wrap=False):
    s = int(start_sec * SR)
    if wrap:
        idx = (s + np.arange(len(ev))) % len(buf)
        np.add.at(buf, idx, ev)
        return
    if s >= len(buf):
        return
    e = min(len(buf), s + len(ev))
    buf[s:e] += ev[: e - s]


def smooth(x, sec):
    k = min(int(sec * SR), len(x))
    if k < 3:
        return x
    w = np.hanning(k)
    w /= w.sum()
    xp = np.concatenate([np.full(k, x[0]), x, np.full(k, x[-1])])
    return np.convolve(xp, w, mode="same")[k:k + len(x)]


def curve(points, n):
    """Interpolate control points: scalar, evenly spaced list, or (frac, value) pairs."""
    if np.isscalar(points):
        return np.full(n, float(points))
    pts = list(points)
    if isinstance(pts[0], tuple):
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
    else:
        xs = np.linspace(0, 1, len(pts))
        ys = pts
    return np.interp(np.linspace(0, 1, n), xs, ys)


def osc(f):
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def midi(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def thump(f, d, decay, drop=0.6, drop_tau=0.02):
    t = t_axis(d)
    pitch = f * (1 + drop * np.exp(-t / drop_tau))
    return osc(pitch) * env_ad(len(t), 0.002, decay)


def modal(freqs, amps, taus, d, scale=1.0):
    t = t_axis(d)
    x = np.zeros(len(t))
    for f, a, tau in zip(freqs, amps, taus):
        x += a * np.sin(2 * np.pi * f * scale * t) * np.exp(-t / tau)
    return x * np.clip(t / 0.0008, 0, 1)


def bubble(f0, d=0.06, rise=1.8, tau=0.02):
    t = t_axis(d)
    f = f0 * (1 + rise * t / d)
    return osc(f) * env_ad(len(t), 0.001, tau)


def grains(d, rate, lo, hi, gmin=0.001, gmax=0.006, amp_fn=None, t0=0.0):
    buf = np.zeros(n_of(d))
    for _ in range(rng.poisson(rate * d)):
        st = rng.uniform(t0, d)
        g = rng.uniform(gmin, gmax)
        ev = noise(g) * env_ad(n_of(g), 0.0003, g / 3) * rng.uniform(0.3, 1.0)
        if amp_fn is not None:
            ev *= amp_fn(st)
        place(buf, ev, st)
    return bandpass(buf, lo, hi)


def svf_bp(x, fc, q=2.0):
    """Chamberlin state-variable band-pass with a time-varying centre frequency."""
    fc = np.broadcast_to(np.clip(fc, 20, 5000), x.shape)
    fco = 2 * np.sin(np.pi * fc / SR)
    damp = 1.0 / q
    low = band = 0.0
    y = np.empty_like(x)
    for i in range(len(x)):
        high = x[i] - low - damp * band
        band += fco[i] * high
        low += fco[i] * band
        y[i] = band
    return y


def brown(sec):
    x = np.cumsum(noise(sec))
    x = highpass(x, 20)
    return x / (np.max(np.abs(x)) + 1e-9)


def reverb(x, tau=0.3, wet=0.25, lp=4000, pre=0.015, tail=None):
    """Convolution with a synthetic, darkening noise impulse response."""
    L = tau * 6.5
    t = t_axis(L)
    bright = lowpass(noise(L), lp) * np.exp(-t / (tau * 0.6))
    dark = lowpass(noise(L), lp * 0.35) * np.exp(-t / tau)
    ir = np.concatenate([np.zeros(n_of(pre)), 0.6 * bright + dark])
    ir /= np.sqrt(np.sum(ir ** 2))
    tail = L if tail is None else tail
    dry = np.concatenate([x, np.zeros(n_of(tail))])
    w = signal.fftconvolve(dry, ir)[: len(dry)]
    w *= np.std(x) / (np.std(w[: len(x)]) + 1e-9)
    return dry * (1 - wet) + w * wet


def seamless(x, fade_sec=0.5):
    """Cross-fade the tail into the head so the clip loops cleanly."""
    f = n_of(fade_sec)
    head = x[:f].copy()
    tail = x[-f:]
    ramp = np.sin(np.linspace(0, np.pi / 2, f)) ** 2
    x = x[:-f].copy()
    x[:f] = head * ramp + tail * (1 - ramp)
    return x


def loop_filter(x, fn):
    """Apply a filter circularly so it does not create a seam at the loop point."""
    n = len(x)
    return fn(np.tile(x, 3))[n:2 * n]


def finish(x, loop=False, fade_out=0.03):
    x = np.asarray(x, dtype=float)
    if loop:
        x = x - np.mean(x)
    else:
        x = highpass(x, 22)
        pk = np.max(np.abs(x)) + 1e-12
        above = np.nonzero(np.abs(x) > pk * 10 ** (-45 / 20))[0]
        start = max(0, above[0] - n_of(0.004))
        end = min(len(x), above[-1] + n_of(0.02))
        x = x[start:end]
        fi = n_of(0.003)
        x[:fi] *= np.linspace(0, 1, fi)
        fo = min(len(x) // 3, n_of(fade_out))
        x[-fo:] *= np.cos(np.linspace(0, np.pi / 2, fo)) ** 2
    return x / (np.max(np.abs(x)) + 1e-12) * PEAK


def write(name, x, loop=False, quality=3, fade_out=0.03):
    x = finish(x, loop, fade_out)
    os.makedirs(OUT, exist_ok=True)
    fd, path = tempfile.mkstemp(suffix=".wav")
    os.close(fd)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes())
    dst = os.path.normpath(os.path.join(OUT, f"template_{name}.ogg"))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-ac", "1", "-c:a", "libvorbis",
                    "-fflags", "+bitexact", "-flags:a", "+bitexact",
                    "-q:a", str(quality), dst], check=True)
    os.remove(path)
    print(f"wrote {dst}  ({len(x) / SR:.2f} s)")


# ---------------------------------------------------------------- creature voices
def res(fk, F, B):
    return 1.0 / (1.0 + ((fk - F) / B) ** 2)


def harmonic(f, spec, fmax, kmax=60):
    ph = 2 * np.pi * np.cumsum(f) / SR
    out = np.zeros(len(f))
    fmin = np.min(f)
    for k in range(1, kmax + 1):
        if k * fmin > fmax:
            break
        fk = k * f
        taper = np.clip((fmax - fk) / (0.25 * fmax), 0, 1)
        out += spec(fk, k) * taper * np.sin(k * ph + 0.7 * k)
    return out


def render_fluffle(f, amp, op):
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph + 0.22 * op * np.sin(ph)) + 0.08 * np.sin(2 * ph + 0.5)
    x = x * amp
    breath = unit(bandpass(noise(len(f) / SR), 3000, 7000)) * amp * 0.025
    return lowpass(x + breath, 7000)


def render_snootle(f, amp, op):
    def spec(fk, k):
        g = (0.55 * res(fk, 290, 90) + res(fk, 520 + 260 * op, 130)
             + 0.6 * res(fk, 1150 + 300 * op, 180) + 0.18 * res(fk, 2500, 320) + 0.03)
        return g * k ** -0.9
    x = harmonic(f, spec, 4200)
    x = unit(x) * amp
    # a hint of kazoo buzz, gated by the voice phase and kept soft
    ph = 2 * np.pi * np.cumsum(f) / SR
    gate = (0.5 + 0.5 * np.cos(ph)) ** 6
    buzz = unit(bandpass(noise(len(f) / SR), 900, 2800)) * gate * amp * 0.06
    return lowpass(x + buzz, 4500)


def render_moomph(f, amp, op):
    def spec(fk, k):
        vowel = res(fk, 300 + 280 * op, 80) + 0.5 * res(fk, 760 + 320 * op, 140) + 0.06 * res(fk, 2300, 300)
        nasal = res(fk, 230, 60) + 0.08 * res(fk, 900, 200)
        return (op * vowel + (1 - op) * 0.9 * nasal + 0.01) * k ** -1.1
    x = unit(harmonic(f, spec, 2600)) * amp
    breath = unit(bandpass(noise(len(f) / SR), 200, 1600)) * amp * (0.35 + 0.65 * op) * 0.12
    return lowpass(x + breath, 3000)


SPECIES = {
    "fluffle": dict(lo=950, hi=2300, render=render_fluffle, vib_rate=8.5, scoop=0.0, smooth=0.008,
                    open=[(0, 0.3), (0.2, 1), (0.8, 1), (1, 0.5)], breath_band=(1800, 5500), puff=0.0),
    "snootle": dict(lo=300, hi=880, render=render_snootle, vib_rate=5.8, scoop=-2.0, smooth=0.015,
                    open=[(0, 0.2), (0.15, 1), (0.85, 1), (1, 0.4)], breath_band=(500, 2600), puff=0.0),
    "moomph": dict(lo=90, hi=250, render=render_moomph, vib_rate=4.8, scoop=-1.0, smooth=0.025,
                   open=[(0, 0.0), (0.3, 0.85), (0.75, 0.75), (1, 0.0)], breath_band=(150, 1200), puff=0.3),
}


def V(start, dur, p, amp=1.0, vib=0.0, vib_rate=None, op=None, att=0.02, rel=0.06, puff=None):
    return dict(kind="voice", start=start, dur=dur, p=p, amp=amp, vib=vib, vib_rate=vib_rate,
                op=op, att=att, rel=rel, puff=puff)


def N(start, dur, amp, band=None, power=2.0):
    return dict(kind="noise", start=start, dur=dur, amp=amp, band=band, power=power)


def render_phrase(sp, events, pad=0.3):
    total = max(e["start"] + e["dur"] for e in events) + pad
    buf = np.zeros(n_of(total))
    for e in events:
        n = n_of(e["dur"])
        t = np.arange(n) / SR
        if e["kind"] == "noise":
            lo, hi = e["band"] or sp["breath_band"]
            x = unit(bandpass(noise(e["dur"]), lo, hi)) * hump(n, e["power"]) * e["amp"]
            place(buf, x, e["start"])
            continue
        p = smooth(curve(e["p"], n), sp["smooth"])
        f = sp["lo"] * (sp["hi"] / sp["lo"]) ** p
        if sp["scoop"]:
            f *= 2 ** (sp["scoop"] / 12 * np.exp(-t / 0.035))
        if e["vib"]:
            rate = e["vib_rate"] or sp["vib_rate"]
            ramp = np.clip(t / max(0.25 * e["dur"], 0.03), 0, 1)
            wob = np.sin(2 * np.pi * rate * t + rng.uniform(0, 6.28))
            f *= 2 ** (e["vib"] / 12 * wob * ramp)
        jit = smooth(noise(e["dur"]), 0.04)
        f *= 1 + 0.005 * jit / (np.std(jit) + 1e-9)
        amp = curve(e["amp"], n) * ar_env(n, e["att"], e["rel"])
        op = curve(e["op"] if e["op"] is not None else sp["open"], n)
        x = sp["render"](f, amp, op)
        place(buf, x, e["start"])
        puff = sp["puff"] if e["puff"] is None else e["puff"]
        if puff:
            pd = 0.09
            pf = unit(lowpass(noise(pd), 900)) * env_ad(n_of(pd), 0.008, 0.025) * puff * float(np.max(amp))
            place(buf, pf, e["start"] + e["dur"] - 0.03)
    return buf


def mood_events(mood, species):
    if mood == "happy":
        return [V(0.00, 0.11, [0.25, 0.5], 0.75),
                V(0.14, 0.11, [0.35, 0.62], 0.85),
                V(0.29, 0.42, [0.45, 0.92, 1.0, 0.86], [0.8, 1, 1, 0.7], vib=0.5, rel=0.1)]
    if mood == "sad":
        return [V(0.00, 0.18, [0.45, 0.52, 0.42], 0.55),
                V(0.24, 0.9, [0.62, 0.64, 0.46, 0.26, 0.1], [0.7, 1, 0.8, 0.5, 0.25], vib=0.35, vib_rate=5.0,
                  rel=0.25, att=0.05)]
    if mood == "hungry":
        return [V(0.00, 0.30, [0.35, 0.75, 0.55], [0.8, 1, 0.8], op=[0.3, 1, 0.7], rel=0.08),
                V(0.46, 0.42, [0.42, 0.86, 0.82, 0.56], [0.9, 1, 1, 0.7], op=[0.3, 1, 1, 0.6], vib=0.4,
                  vib_rate=8.0, rel=0.1)]
    if mood == "playful":
        ev = []
        for i, base in enumerate([0.8, 0.62, 0.84, 0.58, 0.74, 0.5, 0.68]):
            ev.append(V(i * 0.08, 0.065, [base - 0.06, base + 0.06, base - 0.02], 0.65 + 0.05 * (i % 2),
                        att=0.008, rel=0.025, puff=0.0))
        ev.append(V(0.58, 0.14, [0.55, 0.95, 0.9], 0.9, att=0.01, rel=0.05, puff=0.0))
        return ev
    if mood == "sleepy":
        ev = [V(0.00, 0.78, [0.3, 0.55, 0.6, 0.4, 0.14], [0.35, 1, 0.9, 0.5, 0.15],
                op=[0.2, 1, 1, 0.5, 0.0], vib=0.2, vib_rate=4.0, att=0.08, rel=0.25)]
        for st, scale in [(0.98, 1.0), (1.48, 0.7)]:
            ev.append(N(st, 0.32 * scale + 0.05, 0.32 * scale))  # inhale
            if species == "fluffle":  # tiny whistling exhale
                ev.append(V(st + 0.36 * scale + 0.05, 0.26 * scale, [0.45, 0.3], 0.22 * scale,
                            att=0.06, rel=0.12, puff=0.0))
            else:  # low snorkly "hmmm" exhale
                ev.append(V(st + 0.36 * scale + 0.05, 0.28 * scale, [0.22, 0.05], 0.3 * scale,
                            op=0.25, att=0.06, rel=0.12))
            ev.append(N(st + 0.36 * scale + 0.05, 0.28 * scale, 0.14 * scale))
        return ev
    if mood == "whimper":
        return [V(0.00, 0.42, [0.5, 0.68, 0.6, 0.42], [0.5, 1, 0.8, 0.3], vib=0.6, vib_rate=6.5,
                  att=0.04, rel=0.12),
                V(0.50, 0.62, [0.62, 0.56, 0.38, 0.2], [0.6, 0.9, 0.6, 0.2], vib=0.7, vib_rate=6.0,
                  att=0.05, rel=0.2),
                N(1.22, 0.07, 0.22, band=(1800, 5000), power=1.0),  # sniffle
                N(1.33, 0.08, 0.18, band=(1800, 5000), power=1.0),
                V(1.52, 0.45, [0.36, 0.3, 0.12], [0.3, 0.45, 0.12], op=0.4, vib=0.4, vib_rate=5.5,
                  att=0.06, rel=0.2)]
    raise ValueError(mood)


def creature(species, mood):
    def gen():
        sp = SPECIES[species]
        x = render_phrase(sp, mood_events(mood, species))
        if mood in ("whimper", "sleepy", "sad"):
            x = reverb(x, tau=0.12, wet=0.12, lp=4000, tail=0.4)
        write(f"{species}_{mood}", x)
    return gen


# ---------------------------------------------------------------- tonal helpers
def bell_tone(f, d, tau, partials=((1.0, 1.0, 1.0), (2.0, 0.18, 0.35), (3.0, 0.05, 0.2)), click=0.0):
    t = t_axis(d)
    x = np.zeros(len(t))
    for ratio, a, tr in partials:
        x += a * np.sin(2 * np.pi * f * ratio * t) * np.exp(-t / (tau * tr))
    x *= np.clip(t / 0.002, 0, 1)
    if click:
        x += click * unit(bandpass(noise(d), f, min(f * 4, 9000))) * env_ad(len(t), 0.0005, 0.004)
    return x


GLOCK = ((1.0, 1.0, 1.0), (2.76, 0.22, 0.25), (5.4, 0.06, 0.08), (1.003, 0.3, 0.9))


def pluck(f, d, tau=0.9, bright=1.6, lp=3000):
    t = t_axis(d)
    x = np.zeros(len(t))
    for k in range(1, 12):
        if k * f > lp * 1.5:
            break
        x += k ** -bright * np.sin(2 * np.pi * k * f * t + 0.3 * k) * np.exp(-t * k ** 0.7 / tau)
    x *= np.clip(t / 0.003, 0, 1)
    return lowpass(x, lp)


def crack(scale=1.0):
    d = 0.14
    buf = np.zeros(n_of(d))
    for _ in range(rng.integers(5, 10)):
        st = min(rng.exponential(0.014), 0.09)
        g = rng.uniform(0.001, 0.0035)
        place(buf, noise(g) * env_ad(n_of(g), 0.0002, g / 3) * rng.uniform(0.4, 1), st)
    x = unit(bandpass(buf, 1300, 7000))
    body = modal([1150 * scale, 2350 * scale, 3650 * scale], [1, 0.5, 0.25], [0.02, 0.012, 0.007], d)
    return x + 0.35 * body + 0.25 * thump(220 * scale, d, 0.02)


# ---------------------------------------------------------------- effects
def egg_tap():
    buf = np.zeros(n_of(1.0))
    for st, f, a in [(0.02, 340, 1.0), (0.27, 320, 0.85), (0.52, 360, 0.7)]:
        d = 0.3
        n = n_of(d)
        x = unit(bandpass(noise(d), f * 0.6, f * 2.4)) * env_ad(n, 0.001, 0.02)
        x += 0.8 * np.sin(2 * np.pi * f * t_axis(d)) * env_ad(n, 0.001, 0.045)
        x += 0.6 * thump(140, d, 0.05)
        x += 0.25 * modal([620, 1340], [1, 0.5], [0.12, 0.06], d)
        place(buf, x * a, st)
    write("egg_tap", lowpass(buf, 1100, 4))


def egg_coo():
    d = 1.4
    buf = np.zeros(n_of(d))
    for st, dur, pts, a in [(0.05, 0.42, [360, 455, 410], 0.9), (0.5, 0.62, [420, 470, 430, 330], 1.0)]:
        n = n_of(dur)
        t = np.arange(n) / SR
        f = smooth(curve(pts, n), 0.03) * (1 + 0.018 * np.sin(2 * np.pi * 5.0 * t))
        ph = 2 * np.pi * np.cumsum(f) / SR
        x = (np.sin(ph) + 0.3 * np.sin(2 * ph) + 0.08 * np.sin(3 * ph)) * ar_env(n, 0.07, 0.2) * a
        place(buf, x, st)
    buf = lowpass(buf, 850, 4)  # muffled by the shell
    for st, m in [(0.25, 88), (0.55, 91), (0.8, 96), (1.0, 93)]:
        place(buf, bell_tone(midi(m), 0.8, 0.3) * 0.07, st)
    buf += unit(bandpass(noise(d), 3000, 8000)) * hump(len(buf), 2) * 0.012
    write("egg_coo", reverb(buf, tau=0.25, wet=0.35, tail=0.6), fade_out=0.2)


def hatch_crack():
    buf = np.zeros(n_of(1.0))
    for st, a, s in [(0.03, 0.7, 1.0), (0.3, 1.0, 0.92), (0.43, 0.6, 1.08), (0.72, 0.9, 0.97)]:
        place(buf, crack(s) * a, st)
    write("hatch_crack", lowpass(buf, 8000))


def hatch_burst():
    d = 2.2
    buf = np.zeros(n_of(d))
    place(buf, crack(1.0) * 0.8, 0.0)
    pop = thump(170, 0.4, 0.06, drop=1.0, drop_tau=0.015) + unit(bandpass(noise(0.4), 300, 2200)) * env_ad(n_of(0.4), 0.002, 0.035) * 0.7
    place(buf, pop, 0.05)
    for _ in range(10):  # shell fragments
        place(buf, crack(rng.uniform(1.3, 1.8)) * rng.uniform(0.1, 0.25), rng.uniform(0.08, 0.4))
    notes = [84, 86, 88, 91, 93, 96, 98, 100, 103]  # C6 pentatonic, rising
    for i, m in enumerate(notes):
        place(buf, bell_tone(midi(m), 0.9, 0.35, click=0.05) * (0.3 - 0.012 * i), 0.25 + i * 0.15)
    t = t_axis(d)
    fc = np.interp(t, [0.2, 1.7], [1800, 4800])
    sh = svf_bp(noise(d), fc, 3.0)
    buf += unit(sh) * np.clip((t - 0.2) / 0.6, 0, 1) * np.exp(-np.maximum(t - 1.0, 0) / 0.4) * 0.05
    write("hatch_burst", reverb(buf, tau=0.35, wet=0.3, tail=0.8), fade_out=0.3)


def fanfare():
    d = 3.4
    buf = np.zeros(n_of(d))
    mel = [(0.00, 79, 0.75), (0.10, 84, 0.8), (0.20, 88, 0.85), (0.30, 91, 1.0),
           (0.62, 88, 0.75), (0.74, 89, 0.75), (0.86, 91, 0.85), (1.15, 96, 1.0)]
    for st, m, a in mel:
        place(buf, bell_tone(midi(m), 1.8, 0.7, GLOCK) * a * 0.5, st)
    pl = [(0.00, [48, 60]), (0.30, [55, 64]), (0.62, [53, 69]), (0.86, [55, 71])]
    for st, ms in pl:
        for m in ms:
            place(buf, pluck(midi(m), 1.2, 0.6) * 0.35, st)
    for i, m in enumerate([48, 60, 64, 67, 72, 76]):  # rolled final chord
        place(buf, pluck(midi(m), 2.2, 1.1) * 0.32, 1.15 + i * 0.035)
    for i in range(8):  # sparkle trill
        place(buf, bell_tone(midi(100 if i % 2 == 0 else 103), 0.6, 0.15) * 0.1 * (1 - i / 9), 1.3 + i * 0.09)
    write("fanfare", reverb(buf, tau=0.3, wet=0.25, tail=0.6), fade_out=0.4)


def stage_up():
    d = 1.6
    buf = np.zeros(n_of(d))
    for i, m in enumerate([84, 88, 91, 96, 100]):
        place(buf, bell_tone(midi(m), 1.2, 0.45, GLOCK) * (0.6 + 0.08 * i), i * 0.085)
    t = t_axis(d)
    sh = svf_bp(noise(d), np.interp(t, [0, 0.8], [2000, 5000]), 3.0)
    buf += unit(sh) * hump(len(t), 2) * np.exp(-t / 0.6) * 0.06
    write("stage_up", reverb(buf, tau=0.28, wet=0.25, tail=0.4), fade_out=0.3)


def dig():
    d = 0.85
    buf = np.zeros(n_of(d))
    for st, a, dur in [(0.02, 1.0, 0.18), (0.36, 0.65, 0.15)]:
        n = n_of(dur)
        x = grains(dur, 1800, 300, 3000, 0.001, 0.005) * env_ad(n, 0.006, 0.05) * 3
        x += unit(lowpass(noise(dur), 260)) * env_ad(n, 0.004, 0.04) * 0.8
        place(buf, x * a, st)
    sprinkle = grains(0.35, 120, 1000, 5000, 0.001, 0.004) * 1.5
    place(buf, sprinkle * hump(len(sprinkle), 1) * 0.5, 0.5)
    write("dig", lowpass(buf, 5000))


def harvest_pop():
    d = 0.75
    buf = np.zeros(n_of(d))
    r = grains(0.42, 900, 500, 4000, 0.001, 0.006, amp_fn=lambda s: 0.3 + s / 0.42)
    r += unit(lowpass(noise(0.42), 300)) * hump(n_of(0.42), 2) * 0.25
    place(buf, r, 0.0)
    t = t_axis(0.25)
    f = 350 * (900 / 350) ** (1 - np.exp(-t / 0.02))
    pop = (osc(f) + 0.15 * osc(2 * f)) * env_ad(len(t), 0.002, 0.04)
    pop += unit(bandpass(noise(0.25), 800, 3000)) * env_ad(len(t), 0.0005, 0.004) * 0.3
    place(buf, pop * 1.1, 0.43)
    place(buf, grains(0.2, 80, 1500, 5000) * 0.4, 0.5)
    write("harvest_pop", buf)


def water_pour():
    d = 1.45
    t = t_axis(d)
    n = len(t)
    env = np.clip(t / 0.08, 0, 1) * np.clip((1.38 - t) / 0.3, 0, 1)
    wob = 1 + 0.3 * smooth(noise(d), 0.05) / 0.05
    stream = unit(bandpass(noise(d), 400, 2500)) * 0.35 + unit(bandpass(noise(d), 150, 600)) * 0.25
    buf = stream * env * np.clip(wob, 0.4, 1.6)
    for _ in range(70):
        st = rng.uniform(0.05, 1.25)
        bd = rng.uniform(0.03, 0.07)
        place(buf, bubble(rng.uniform(350, 1300), bd, rng.uniform(1.0, 2.5), bd / 3) * rng.uniform(0.1, 0.35), st)
    for _ in range(6):  # gurgles
        st = rng.uniform(0.1, 1.1)
        place(buf, bubble(rng.uniform(160, 300), 0.1, 1.2, 0.035) * 0.45, st)
    write("water_pour", lowpass(buf, 5000), fade_out=0.08)


def well_crank():
    d = 2.1
    buf = np.zeros(n_of(d))
    for st, dur, r0, r1 in [(0.0, 0.42, 32, 55), (0.55, 0.42, 30, 52), (1.08, 0.38, 34, 58)]:
        n = n_of(dur)
        rate = np.linspace(r0, r1, n) * (1 + 0.15 * smooth(rng.standard_normal(n), 0.02) / 0.03)
        ph = np.cumsum(rate) / SR
        pulses = np.zeros(n)
        idx = np.nonzero(np.diff(np.floor(ph)) > 0)[0]
        pulses[idx] = rng.uniform(0.5, 1.0, len(idx))
        x = np.zeros(n)
        for fc, q, a in [(520, 8, 1.0), (1150, 10, 0.6), (1900, 12, 0.25)]:
            b, aa = signal.iirpeak(fc, q, fs=SR)
            x += a * signal.lfilter(b, aa, pulses)
        x = unit(x) * hump(n, 1.0) * 0.45
        place(buf, x, st)
        place(buf, modal([300, 760], [1, 0.4], [0.04, 0.02], 0.12) * 0.3, st)
    t = t_axis(d)
    rope = grains(d, 500, 1500, 5000, 0.002, 0.008) * np.clip(t / 0.2, 0, 1) * np.clip((1.55 - t) / 0.2, 0, 1)
    buf += rope * 0.6
    sl = 0.5
    slosh = unit(lowpass(noise(sl), 1200)) * hump(n_of(sl), 1.5) * 0.4
    for _ in range(8):
        place(slosh, bubble(rng.uniform(280, 700), 0.05, 1.5, 0.015) * 0.3, rng.uniform(0.05, 0.4))
    place(buf, slosh, 1.55)
    write("well_crank", lowpass(buf, 6000), fade_out=0.1)


def cook_bubble():
    L = 3.0
    bed = seamless(unit(lowpass(noise(L + 0.5), 450)) * 0.12, 0.5)[: n_of(L)]
    buf = bed.copy()
    for _ in range(46):
        st = rng.uniform(0, L)
        bd = rng.uniform(0.04, 0.09)
        place(buf, bubble(rng.uniform(180, 650), bd, rng.uniform(1.0, 2.8), bd / 3) * rng.uniform(0.15, 0.55),
              st, wrap=True)
    for _ in range(5):  # big lazy blubs
        place(buf, bubble(rng.uniform(110, 170), 0.14, 0.8, 0.045) * 0.6, rng.uniform(0, L), wrap=True)
    buf = loop_filter(buf, lambda x: lowpass(x, 3500))
    write("cook_bubble", buf, loop=True)


def chop():
    buf = np.zeros(n_of(1.0))
    for st, a in [(0.03, 1.0), (0.28, 0.85), (0.5, 0.95), (0.76, 0.8)]:
        s = rng.uniform(0.95, 1.05)
        x = modal([210, 520, 1150, 2100], [1, 0.6, 0.35, 0.15], [0.05, 0.03, 0.02, 0.012], 0.2, s)
        x += unit(bandpass(noise(0.2), 800, 4000)) * env_ad(n_of(0.2), 0.0005, 0.006) * 0.6
        x += grains(0.2, 600, 1500, 6000, 0.001, 0.003) * np.exp(-t_axis(0.2) / 0.03) * 1.5
        place(buf, x * a, st)
    write("chop", buf)


def munch():
    buf = np.zeros(n_of(1.25))
    for i, st in enumerate([0.0, 0.22, 0.43, 0.64, 0.87]):
        a = 1.0 - 0.13 * i
        dur = 0.16
        n = n_of(dur)
        crunch = grains(dur, 2500 * a, 700, 4500, 0.001, 0.004) * env_ad(n, 0.004, 0.04) * 3 * a
        wet = unit(lowpass(noise(dur), 700)) * env_ad(n, 0.01, 0.05) * 0.35
        tt = np.arange(n) / SR
        nom = (osc(np.full(n, 190.0) * (1 + 0.1 * tt / dur)) + 0.4 * osc(np.full(n, 380.0))) * hump(n, 2) * 0.2
        place(buf, crunch + wet + lowpass(nom, 700), st)
    write("munch", buf)


def slurp():
    buf = np.zeros(n_of(1.0))
    for i, st in enumerate([0.02, 0.25, 0.48, 0.72]):
        d = 0.17
        n = n_of(d)
        t = np.arange(n) / SR
        f = 350 * (1000 / 350) ** (t / d) ** 0.7
        tex = 0.6 + 0.4 * unit(smooth(noise(d), 0.004))
        x = osc(f) * hump(n, 2) * tex * 0.5
        x += unit(svf_bp(noise(d), f * 1.5, 3.0)) * hump(n, 2) * 0.4
        place(buf, x * (1 - 0.1 * i), st)
        place(buf, bubble(rng.uniform(800, 1100), 0.05, 1.5, 0.012) * 0.25, st + d - 0.02)
    write("slurp", lowpass(buf, 4000))


def bowl_clink():
    buf = np.zeros(n_of(0.45))
    for st, a, s in [(0.0, 1.0, 1.0), (0.07, 0.35, 1.01), (0.115, 0.12, 0.99)]:
        x = modal([310, 690, 1240, 1900], [1, 0.7, 0.4, 0.2], [0.09, 0.06, 0.035, 0.02], 0.35, s)
        x += unit(lowpass(noise(0.35), 3000)) * env_ad(n_of(0.35), 0.0005, 0.003) * 0.4
        place(buf, x * a, st)
    write("bowl_clink", buf)


def scoop():
    d = 0.75
    buf = np.zeros(n_of(d))
    scr = grains(0.13, 1500, 1200, 4500, 0.001, 0.004) * hump(n_of(0.13), 1) * 1.5
    place(buf, scr, 0.0)
    sd = 0.5
    t = t_axis(sd)
    fc = np.interp(t, [0, 0.15, 0.35, 0.5], [280, 750, 500, 350])
    sq = unit(svf_bp(noise(sd), fc, 5.0)) * hump(len(t), 1.5) * 0.6
    sq += osc(fc * 0.5) * hump(len(t), 3) * 0.25
    place(buf, lowpass(sq, 2000), 0.1)
    for _ in range(6):
        place(buf, bubble(rng.uniform(250, 500), 0.06, 1.2, 0.02) * 0.3, rng.uniform(0.15, 0.5))
    t2 = t_axis(0.12)
    slop = osc(600 * (200 / 600) ** (t2 / 0.12)) * env_ad(len(t2), 0.005, 0.04) * 0.5
    place(buf, slop, 0.56)
    write("scoop", buf)


def brush():
    buf = np.zeros(n_of(1.25))
    for st in [0.02, 0.41, 0.8]:
        d = 0.34
        n = n_of(d)
        t = np.arange(n) / SR
        bristle = 1 + 0.8 * (rng.random(n) > 0.97) * rng.random(n)
        x = unit(svf_bp(noise(d), np.interp(t, [0, d], [2400, 4200]), 1.3)) * bristle
        place(buf, x * hump(n, 1.5) * rng.uniform(0.8, 1.0), st)
    write("brush", lowpass(highpass(buf, 900), 5500))


def wash():
    d = 1.55
    t = t_axis(d)
    buf = np.zeros(n_of(d))
    for st, a in [(0.0, 1.0), (0.62, 0.6)]:
        sp = unit(bandpass(noise(0.5), 300, 3500)) * env_ad(n_of(0.5), 0.01, 0.13) * a
        place(buf, sp, st)
    fc = 800 + 300 * np.sin(2 * np.pi * 1.7 * t)
    buf += unit(svf_bp(noise(d), fc, 2.0)) * np.clip(t / 0.1, 0, 1) * np.exp(-t / 0.9) * 0.3
    for _ in range(55):  # soapy bubble pops
        place(buf, bubble(rng.uniform(1200, 3500), 0.025, 1.0, rng.uniform(0.004, 0.012)) * rng.uniform(0.08, 0.25),
              rng.uniform(0.1, 1.45))
    for _ in range(10):
        place(buf, bubble(rng.uniform(400, 900), 0.05, 1.5, 0.015) * 0.25, rng.uniform(0.05, 1.0))
    write("wash", lowpass(buf, 6500), fade_out=0.1)


def step_small():
    d = 0.15
    n = n_of(d)
    x = unit(lowpass(noise(d), 600)) * env_ad(n, 0.003, 0.02)
    x += thump(170, d, 0.025, drop=0.4) * 0.6
    x += unit(bandpass(noise(d), 1500, 4000)) * env_ad(n, 0.004, 0.01) * 0.1
    write("step_small", x)


def step_big():
    d = 0.75
    n = n_of(d)
    x = thump(48, d, 0.16, drop=1.0, drop_tau=0.03)
    x += thump(95, d, 0.07) * 0.4
    x += lowpass(brown(d), 120) * env_ad(n, 0.02, 0.25) * 0.8
    x += unit(bandpass(noise(d), 100, 500)) * env_ad(n, 0.003, 0.04) * 0.5
    write("step_big", x, fade_out=0.1)


def fall_whistle():
    d = 1.6
    t = t_axis(d)
    f = 1700 * (380 / 1700) ** ((t / d) ** 1.3) * (1 + 0.015 * np.sin(2 * np.pi * 5 * t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = (np.sin(ph) + 0.08 * np.sin(2 * ph)) * ar_env(len(t), 0.05, 0.15)
    x += unit(bandpass(noise(d), 1000, 4000)) * 0.03 * ar_env(len(t), 0.05, 0.15)
    write("fall_whistle", x)


def fall_land():
    d = 0.85
    t = t_axis(d)
    n = len(t)
    x = thump(90, d, 0.06) * 0.8 + unit(lowpass(noise(d), 400)) * env_ad(n, 0.002, 0.03) * 0.5
    wobble = np.sin(2 * np.pi * 11 * t)
    f = 200 * (1 + 0.25 * np.exp(-t / 0.3) * wobble) * (1 + 0.6 * np.exp(-t / 0.05))
    ph = 2 * np.pi * np.cumsum(f) / SR
    wah = 0.5 + 0.5 * wobble * np.exp(-t / 0.3)
    boing = sum((k ** -1.5) * (1 + (k > 2) * (wah - 0.5)) * np.sin(k * ph) for k in range(1, 7))
    x += lowpass(boing, 2500) * env_ad(n, 0.003, 0.28) * 0.7
    write("fall_land", x, fade_out=0.1)


def balloon_burner():
    d = 1.45
    t = t_axis(d)
    n = len(t)
    env = np.clip(t / 0.08, 0, 1) * np.clip((1.4 - t) / 0.35, 0, 1) ** 1.5
    flick = np.clip(1 + 0.35 * unit(smooth(noise(d), 0.02)), 0.4, 1.6)
    roar = unit(bandpass(noise(d), 150, 2500)) * 0.6 + lowpass(brown(d), 200) * 0.7
    roar += unit(svf_bp(noise(d), np.interp(t, [0, 0.3, 1.4], [600, 1000, 700]), 0.8)) * 0.4
    x = roar * env * flick
    x += unit(bandpass(noise(d), 1000, 4000)) * env_ad(n, 0.001, 0.02) * 0.3
    write("balloon_burner", lowpass(x, 4000), fade_out=0.1)


def bell():
    d = 2.3
    f0 = 880.0
    x = modal([f0, f0 * 1.0035, f0 * 2.02, f0 * 2.74, f0 * 3.86, f0 * 5.12],
              [1, 0.6, 0.35, 0.25, 0.12, 0.06], [1.4, 1.2, 0.8, 0.5, 0.3, 0.18], d)
    x += unit(lowpass(noise(d), 4000)) * env_ad(n_of(d), 0.0005, 0.003) * 0.2
    write("bell", x, fade_out=0.3)


def pickup():
    t = t_axis(0.25)
    f = 380 * (900 / 380) ** (1 - np.exp(-t / 0.03))
    x = (osc(f) + 0.15 * osc(2 * f)) * env_ad(len(t), 0.004, 0.05)
    write("pickup", x)


def drop():
    d = 0.3
    x = thump(140, d, 0.035, drop=0.5)
    x += modal([520, 1180], [0.4, 0.2], [0.03, 0.015], d)
    place(x, grains(0.08, 600, 2000, 6000, 0.001, 0.004) * 0.5, 0.0)  # grass rustle
    write("drop", x)


def ball_bounce():
    d = 0.3
    t = t_axis(d)
    n = len(t)
    x = osc(260 * (1 + 0.8 * np.exp(-t / 0.008))) * env_ad(n, 0.001, 0.05)
    x += osc(620 * (1 + 0.06 * t / d)) * env_ad(n, 0.001, 0.04) * 0.4
    x += unit(bandpass(noise(d), 200, 1200)) * env_ad(n, 0.0005, 0.01) * 0.2
    write("ball_bounce", x)


def parachute():
    d = 1.35
    t = t_axis(d)
    rate = np.interp(t, [0, 0.45, 0.5, 1.35], [22, 12, 8, 6]) * (1 + 0.1 * unit(smooth(noise(d), 0.05)))
    flap = (0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(rate) / SR)) ** 2
    fc = 1100 + 400 * unit(smooth(noise(d), 0.03))
    cloth = unit(svf_bp(noise(d), fc, 1.5))
    amp = np.where(t < 0.45, 0.25 + 0.5 * t / 0.45, 0.3 * np.exp(-(t - 0.45) / 0.35))
    x = cloth * flap * amp
    wd = 0.5
    whump = unit(lowpass(noise(wd), 350)) * env_ad(n_of(wd), 0.01, 0.12) + thump(70, wd, 0.1) * 0.7
    place(x, whump * 0.9, 0.45)
    write("parachute", lowpass(x, 4500), fade_out=0.15)


def knock_over():
    buf = np.zeros(n_of(1.0))
    place(buf, grains(0.1, 500, 400, 2500) * 0.4, 0.0)
    clay = ([620, 1480, 2350, 3300], [1, 0.6, 0.3, 0.15], [0.06, 0.035, 0.02, 0.012])
    hits = [(0.1, 1.0), (0.33, 0.8), (0.48, 0.5), (0.58, 0.4), (0.66, 0.3), (0.72, 0.22), (0.77, 0.15), (0.81, 0.1)]
    for i, (st, a) in enumerate(hits):
        s = (0.97 if i % 2 else 1.02) * rng.uniform(0.99, 1.01)
        x = modal(*clay, 0.2, s) + unit(bandpass(noise(0.2), 1000, 5000)) * env_ad(n_of(0.2), 0.0005, 0.003) * 0.3
        if i == 0:
            x += thump(110, 0.2, 0.04) * 0.6
        place(buf, x * a, st)
    place(buf, grains(0.3, 150, 1000, 4000) * 0.3, 0.15)
    write("knock_over", buf)


def pet():
    d = 1.35
    t = t_axis(d)
    n = len(t)
    buf = np.zeros(n)
    for st, dur, rate, a in [(0.0, 0.62, 24, 1.0), (0.68, 0.6, 27, 0.65)]:
        m = n_of(dur)
        tt = np.arange(m) / SR
        ph = (rate * tt) % 1.0
        pulses = np.exp(-((ph - 0.5) / 0.18) ** 2) * (0.75 + 0.25 * rng.random(int(rate * dur) + 2)[(rate * tt).astype(int)])
        body = unit(lowpass(noise(dur), 380, 4)) * 0.7 + osc(np.full(m, rate * 4.0)) * 0.15
        place(buf, body * pulses * hump(m, 1.2) * a, st)
    buf = bandpass(buf, 60, 500)
    for st in [0.1, 0.72]:
        fur = grains(0.4, 400, 2500, 6000, 0.002, 0.006) * hump(n_of(0.4), 2) * 0.12
        place(buf, fur, st)
    write("pet", buf, fade_out=0.1)


def plant_grow():
    d = 0.55
    buf = np.zeros(n_of(d))
    t = t_axis(0.2)
    f = 250 * (1000 / 250) ** ((t / 0.2) ** 0.8)
    bloop = (osc(f) + 0.2 * osc(2 * f)) * ar_env(len(t), 0.01, 0.12)
    place(buf, bloop, 0.0)
    place(buf, bell_tone(midi(96), 0.4, 0.12) * 0.2, 0.15)
    place(buf, bell_tone(midi(103), 0.35, 0.1) * 0.12, 0.22)
    write("plant_grow", reverb(buf, tau=0.15, wet=0.15, tail=0.3))


def stomp_shake():
    d = 1.3
    t = t_axis(d)
    n = len(t)
    x = thump(40, d, 0.25, drop=0.8, drop_tau=0.04)
    x += thump(80, d, 0.12) * 0.3
    trem = 1 + 0.3 * np.sin(2 * np.pi * 7 * t) * np.exp(-t / 0.5)
    x += lowpass(brown(d), 90) * env_ad(n, 0.03, 0.45) * trem * 1.2
    x += grains(d, 300, 250, 900) * env_ad(n, 0.02, 0.3) * 0.5
    write("stomp_shake", lowpass(x, 600), fade_out=0.15)


# ---------------------------------------------------------------- music
CHORDS = {  # bass note, soft accompaniment tones (MIDI)
    "Am": (45, [57, 60, 64]),
    "F": (41, [53, 57, 60]),
    "C": (48, [55, 60, 64]),
    "G": (43, [55, 59, 62]),
    "Dm": (38, [53, 57, 62]),
    "E": (40, [56, 59, 64]),
    "Em": (40, [55, 59, 64]),
}

# (chord, [(beat, length in beats, MIDI note), ...]) per 3/4 bar
SCORE = [
    ("Am", []),
    ("Am", [(0, 2, 76), (2, 1, 72)]),
    ("F", [(0, 1, 69), (1, 1, 72), (2, 1, 77)]),
    ("C", [(0, 2, 76), (2, 1, 74)]),
    ("G", [(0, 2, 74), (2, 1, 71)]),
    ("Am", [(0, 1, 76), (1, 1, 81), (2, 1, 79)]),
    ("F", [(0, 1.5, 77), (1.5, 0.5, 76), (2, 1, 74)]),
    ("Dm", [(0, 1, 74), (1, 1, 72), (2, 1, 69)]),
    ("E", [(0, 2, 71), (2, 1, 68)]),
    ("Am", [(0, 1, 69), (1, 1, 72), (2, 1, 76)]),
    ("F", [(0, 2, 81), (2, 1, 79)]),
    ("C", [(0, 1, 79), (1, 1, 76), (2, 1, 72)]),
    ("G", [(0, 2, 74), (2, 1, 71)]),
    ("F", [(0, 1, 72), (1, 1, 77), (2, 1, 81)]),
    ("G", [(0, 2, 79), (2, 1, 74)]),
    ("Am", [(0, 1.5, 76), (1.5, 0.5, 74), (2, 1, 72)]),
    ("Am", [(0, 3, 69)]),
    ("F", [(0, 1, 81), (1, 1, 79), (2, 1, 77)]),
    ("G", [(0, 2, 79), (2, 1, 74)]),
    ("Em", [(0, 1, 76), (1, 1, 79), (2, 1, 83)]),
    ("Am", [(0, 2, 81), (2, 1, 76)]),
    ("F", [(0, 1, 72), (1, 1, 77), (2, 1, 81)]),
    ("G", [(0, 1.5, 79), (1.5, 0.5, 77), (2, 1, 74)]),
    ("C", [(0, 3, 76)]),
]


def music_box(f, amp):
    tau = float(np.clip(1.2 * (523.0 / f) ** 0.6, 0.45, 2.2))
    d = tau * 5
    t = t_axis(d)
    x = np.sin(2 * np.pi * f * t) * np.exp(-t / tau)
    x += 0.25 * np.sin(2 * np.pi * f * 1.0015 * t) * np.exp(-t / tau)
    x += 0.3 * np.sin(2 * np.pi * 2 * f * t + 0.2) * np.exp(-t / (tau * 0.35))
    x += 0.08 * np.sin(2 * np.pi * 3 * f * t) * np.exp(-t / (tau * 0.2))
    x += 0.05 * np.sin(2 * np.pi * 5.43 * f * t) * np.exp(-t / 0.04)  # tine ping
    return x * np.clip(t / 0.002, 0, 1) * amp


def celesta(f, amp):
    tau = 0.9
    t = t_axis(tau * 4)
    x = (np.sin(2 * np.pi * f * t) + 0.12 * np.sin(2 * np.pi * 2 * f * t) * np.exp(-t / 0.2)) * np.exp(-t / tau)
    return x * np.clip(t / 0.004, 0, 1) * amp


def pad_note(f, d, amp):
    t = t_axis(d)
    x = np.zeros(len(t))
    for det in (0.9985, 1.0015):
        ph = 2 * np.pi * f * det * t + rng.uniform(0, 6.28)
        for k in range(1, 7):
            x += k ** -2.0 * np.sin(k * ph)
    return lowpass(x, 1400) * ar_env(len(t), 0.6, 0.9) * amp


def farewell_music():
    bpm = 80.0
    beat = 60.0 / bpm
    nbeats = len(SCORE) * 3
    durs = np.full(nbeats + 12, beat)
    rit = np.linspace(1.0, 1.45, 8)  # ritardando over the last bars
    durs[nbeats - 8:nbeats] *= rit
    durs[nbeats:] *= 1.45
    starts = np.concatenate([[0.0], np.cumsum(durs)])

    def at(b):  # time of a (fractional) beat
        i = int(np.floor(b))
        return starts[i] + (b - i) * durs[i]

    total = at(nbeats + 2) + 3.5
    mel = np.zeros(n_of(total))
    acc = np.zeros(n_of(total))
    pad = np.zeros(n_of(total))
    for bar, (ch, notes) in enumerate(SCORE):
        b0 = bar * 3
        bass, tones = CHORDS[ch]
        last = bar == len(SCORE) - 1
        hum = lambda: rng.uniform(-0.008, 0.008)
        # melody (an octave doubling adds sparkle in the lifted B section)
        for bt, ln, m in notes:
            v = (0.95 if bt == 0 else 0.8) * rng.uniform(0.92, 1.0)
            place(mel, music_box(midi(m), v), at(b0 + bt) + hum())
            if 17 <= bar <= 20:
                place(mel, music_box(midi(m + 12), v * 0.18), at(b0 + bt) + 0.01)
        # waltz accompaniment: low pluck on 1, broken chord on 2 & 3
        place(acc, pluck(midi(bass), 3.0, 1.0, 1.4, 900) * 0.55, at(b0) + hum())
        if last:
            for i, m in enumerate([60, 67, 72, 76, 79, 84]):  # rolled, hopeful C major
                place(acc, music_box(midi(m), 0.45 - 0.03 * i), at(b0) + 0.09 * i)
            place(acc, pluck(midi(36), 5.0, 2.0, 1.4, 700) * 0.5, at(b0))
        else:
            for bt, ti in [(1, 0), (1.5, 1), (2, 2), (2.5, 1)]:
                place(acc, celesta(midi(tones[ti]), 0.22 * rng.uniform(0.85, 1.0)), at(b0 + bt) + hum())
        # warm pad, overlapping bars
        p_end = at(b0 + (9 if last else 3)) + 0.6
        for m in tones + [tones[0] - 12]:
            place(pad, pad_note(midi(m), p_end - at(b0), 0.07), at(b0))
    place(mel, music_box(midi(96), 0.18), at(nbeats + 1.5))  # last tiny twinkle
    mix = 1.0 * mel + 0.8 * acc + 1.0 * pad
    mix = reverb(mix, tau=0.45, wet=0.3, lp=3500, pre=0.02, tail=0.0)
    t = np.arange(len(mix)) / SR
    mix *= np.clip((total - t) / 4.0, 0, 1) ** 1.5
    write("farewell_music", mix, quality=3, fade_out=0.5)


# ---------------------------------------------------------------- main
JOBS = {}
for _sp in SPECIES:
    for _mood in ("happy", "sad", "hungry", "playful", "sleepy", "whimper"):
        JOBS[f"{_sp}_{_mood}"] = creature(_sp, _mood)
for _fn in (egg_tap, egg_coo, hatch_crack, hatch_burst, fanfare, stage_up, dig, harvest_pop, water_pour,
            well_crank, cook_bubble, chop, munch, slurp, bowl_clink, scoop, brush, wash, step_small, step_big,
            fall_whistle, fall_land, balloon_burner, bell, pickup, drop, ball_bounce, parachute, knock_over,
            pet, plant_grow, stomp_shake, farewell_music):
    JOBS[_fn.__name__] = _fn


if __name__ == "__main__":
    names = sys.argv[1:] or list(JOBS)
    for name in names:
        reseed(name)
        JOBS[name]()
