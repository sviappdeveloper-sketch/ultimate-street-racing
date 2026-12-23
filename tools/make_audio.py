#!/usr/bin/env python3
"""Synthesises every sound of Ultimate Street Racing into assets/audio (original, licence free).

    python3 tools/make_audio.py            # everything
    python3 tools/make_audio.py engine fx music

Loops are built circularly (FFT-domain filters, modulo note placement), so the last
sample flows into the first one by construction.
"""
import os
import subprocess
import sys
import wave

import numpy as np
from scipy.signal import butter, lfilter, sosfilt

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")


def db(x):
    return 10.0 ** (x / 20.0)


# ---------------------------------------------------------------- circular filters
def freqs(n, sr=SR):
    return np.fft.rfftfreq(n, 1.0 / sr)


def cfilt(x, h):
    return np.fft.irfft(np.fft.rfft(x) * h, len(x))


def h_lp(f, fc, order=2):
    return 1.0 / np.sqrt(1.0 + (f / fc) ** (2 * order))


def h_hp(f, fc, order=2):
    r = (f / fc) ** order
    return r / np.sqrt(1.0 + r * r)


def h_peak(f, fc, q, gain_db):
    """Resonant formant with natural (complex) phase."""
    s = 1j * f / fc
    a = db(gain_db)
    return (s * s + s * a / q + 1.0) / (s * s + s / q + 1.0)


def h_band(f, fc, q):
    s = 1j * f / fc
    return (s / q) / (s * s + s / q + 1.0)


def cnoise(n, rng, lo, hi, sr=SR, order=2):
    f = freqs(n, sr)
    x = cfilt(rng.standard_normal(n), h_hp(f, lo, order) * h_lp(f, hi, order))
    return x / (np.std(x) + 1e-12)


def plfo(n, rng, max_cycles, parts=4):
    """Slow periodic random curve in -1..1 with whole cycles over n."""
    t = np.arange(n) / n
    x = np.zeros(n)
    for _ in range(parts):
        x += np.sin(2 * np.pi * (rng.integers(1, max_cycles + 1) * t + rng.random()))
    return x / (np.max(np.abs(x)) + 1e-12)


# ---------------------------------------------------------------- output
def rms_db(x):
    return 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-12)


def level(x, target_rms_db, peak_db=-1.5):
    """Scale to an RMS target; soft-limit whatever would pass the peak ceiling."""
    x = x - np.mean(x)
    x = x * db(target_rms_db - rms_db(x))
    ceil = db(peak_db)
    knee = ceil * 0.6
    a = np.abs(x)
    over = a > knee
    x[over] = np.sign(x[over]) * (knee + (ceil - knee) * np.tanh((a[over] - knee) / (ceil - knee)))
    return x - np.mean(x)


def peak(x, peak_db):
    return x * (db(peak_db) / (np.max(np.abs(x)) + 1e-12))


def fade(x, fi=0.001, fo=0.01):
    x = x.copy()
    a, b = max(1, int(fi * SR)), max(1, int(fo * SR))
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.linspace(1, 0, b) ** 2
    return x


def write_wav(path, x):
    x = np.atleast_2d(x.T).T  # (n, ch)
    rng = np.random.default_rng(1)
    d = (rng.random(x.shape) - rng.random(x.shape)) / 32767.0
    i = np.clip(np.round((x + d * 0.5) * 32767), -32767, 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(x.shape[1])
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(i.tobytes())


def save(name, x):
    write_wav(os.path.join(OUT, name + ".wav"), x)


def save_ogg(name, x, q):
    tmp = os.path.join(OUT, "_tmp.wav")
    write_wav(tmp, x)
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(q),
                    "-map_metadata", "-1", "-fflags", "+bitexact", os.path.join(OUT, name + ".ogg")], check=True)
    os.remove(tmp)


# ---------------------------------------------------------------- engine (V10, 4 stroke)
CYL = 10
ENGINE_RPM = [1000, 2500, 4500, 6500, 8500]
OS = 2  # oversampling for the saturator


def engine_loop(rpm, load, seed):
    """One seamless loop holding a whole number of engine cycles (two crank turns each)."""
    cyl_rng = np.random.default_rng(77)      # the same engine for every rpm point
    cyl_amp = 1.0 + cyl_rng.uniform(-0.16, 0.16, CYL)
    cyl_off = cyl_rng.uniform(-0.025, 0.025, CYL)
    cyl_tau = 1.0 + cyl_rng.uniform(-0.15, 0.15, CYL)
    rng = np.random.default_rng(seed)

    cycles = max(10, int(round(1.6 * rpm / 120.0)))
    n = int(round(cycles * 120.0 / rpm * SR))
    true_rpm = cycles * 120.0 * SR / n
    sr = SR * OS
    m = n * OS
    f = freqs(m, sr)
    period = m / (cycles * CYL)              # samples between firings
    r = (rpm - 1000) / 7500.0

    banks = [np.zeros(m), np.zeros(m)]
    intake = np.zeros(m)
    rough = rng.standard_normal(m)
    rough = cfilt(rough, h_hp(f, 180) * h_lp(f, 2200 + 4500 * r))
    rough /= np.std(rough)
    jitter = (0.028 if load else 0.08) + (0.05 if rpm <= 1000 else 0.0)
    for c in range(cycles):
        cyc_amp = 1.0 + rng.normal(0, jitter * 0.5)
        for k in range(CYL):
            amp = max(0.1, cyl_amp[k] * cyc_amp * (1.0 + rng.normal(0, jitter)))
            start = (c * CYL + k + cyl_off[k] + rng.normal(0, 0.0025 if load else 0.007)) * period
            # blow-down pulse: sharp rise, decay, then the rarefaction tail
            tau = max(0.00035 * sr, period * (0.11 if load else 0.17) * cyl_tau[k])
            i0 = int(np.floor(start))
            ln = int(tau * 9) + 2
            t = (np.arange(ln) + i0 - start) / tau
            t = np.maximum(t, 0.0)
            p = t * np.exp(1.0 - t) - 0.34 * (t / 2.6) * np.exp(1.0 - t / 2.6)
            idx = (i0 + np.arange(ln)) % m
            crack = rough[idx] * np.exp(-t * 0.9) * np.minimum(t * 4, 1) * (0.11 if load else 0.22)
            np.add.at(banks[k % 2], idx, amp * (p + crack))
            ip = np.arange(int(period * 1.4))
            win = np.sin(np.pi * ip / len(ip)) ** 2
            np.add.at(intake, (i0 + int(period * 0.5) + ip) % m, win * cyl_amp[k])

    # two exhaust banks: waveguides with an inverting open end and damped walls
    ex = np.zeros(m)
    for b, (delay, g) in enumerate([(0.00465, 0.52), (0.00522, 0.48)]):
        loop = -g * h_lp(f, 2600, 1) * np.exp(-2j * np.pi * f * delay)
        ex += cfilt(banks[b], 1.0 / (1.0 - loop))
    # muffler and body formants
    h = (h_peak(f, 115, 1.6, 5.0) * h_peak(f, 390, 2.2, 7.0) * h_peak(f, 1150, 2.0, 6.0 if load else 2.0)
         * h_peak(f, 2500, 2.5, (3.0 + 7.0 * r) if load else 1.0) * h_hp(f, 45, 3))
    # pulses are differentiated by radiation from the tail pipe: more so at speed
    h = h * np.sqrt(1.0 + (f / (900.0 - 500.0 * r)) ** 2) / np.sqrt(1.0 + (f / 3500.0) ** 2)
    ex = cfilt(ex, h)
    ex /= np.std(ex)
    drive = (1.0 + 0.9 * r) if load else 0.55
    ex = np.tanh(ex * drive + 0.18) - np.tanh(0.18)
    ex /= np.std(ex)

    # intake roar, pulsing with the inlet valves
    air = rng.standard_normal(m)
    air = cfilt(air, h_hp(f, 350) * h_lp(f, 1800 + 3500 * r) * h_peak(f, 620 + 500 * r, 3.0, 9.0))
    air /= np.std(air)
    intake = (intake - np.mean(intake)) / (np.max(np.abs(intake)) + 1e-9)
    air *= 0.75 + 0.6 * intake
    ex += air * ((0.045 + 0.09 * r) if load else 0.035 + 0.025 * r)

    # mechanical whirr (valve train), locked to the crank
    tt = np.arange(m) / m
    for order, a in [(18, 0.05), (31, 0.035)]:
        ex += a * (0.3 + r) * np.sin(2 * np.pi * order * cycles * tt + order)

    top = (3000 + 8500 * r) if load else (1500 + 4200 * r)
    ex = cfilt(ex, h_lp(f, top, 2) * h_hp(f, 45, 4))
    spec = np.fft.rfft(ex)[: n // 2 + 1]
    spec[-1] = 0
    x = np.fft.irfft(spec, n) / OS
    return x, true_rpm


def make_engine():
    table = []
    for i, rpm in enumerate(ENGINE_RPM):
        for load in (True, False):
            x, true_rpm = engine_loop(rpm, load, 100 + i * 2 + int(load))
            tgt = (-15.5 + i * 0.5) if load else (-19.5 + i * 0.5)
            name = "eng_%s_%d" % ("on" if load else "off", i)
            save(name, level(x, tgt))
            if load:
                table.append(true_rpm)
    print("ENGINE_RPM =", [round(v, 2) for v in table])


# ---------------------------------------------------------------- effect loops
def loop_skid():
    n = int(2.0 * SR)
    rng = np.random.default_rng(5)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for base, amp in [(760, 1.0), (1130, 0.7), (1520, 0.35), (2270, 0.2)]:
        wob = plfo(n, rng, 14) * 0.035 + plfo(n, rng, 90) * 0.008
        ph = np.cumsum(base * (1 + wob)) / SR
        ph *= np.round(ph[-1]) / ph[-1]          # whole cycles, so the loop closes
        am = 0.7 + 0.3 * plfo(n, rng, 40)
        x += amp * am * np.sin(2 * np.pi * ph + 0.6 * cnoise(n, rng, 20, 250))
    f = freqs(n)
    hiss = cnoise(n, rng, 500, 5000)
    x = x * 0.55 + cfilt(hiss, h_peak(f, 1000, 3, 10)) * 0.22 + cnoise(n, rng, 90, 400) * 0.2
    return level(np.tanh(x * 1.2), -18)


def loop_wind():
    n = int(3.0 * SR)
    rng = np.random.default_rng(6)
    x = cnoise(n, rng, 60, 500) * (1 + 0.3 * plfo(n, rng, 9))
    x += 0.55 * cnoise(n, rng, 400, 2600) * (1 + 0.45 * plfo(n, rng, 17))
    x += 0.15 * cnoise(n, rng, 3000, 9000)
    return level(x, -20)


def loop_nitro():
    n = int(2.0 * SR)
    rng = np.random.default_rng(7)
    f = freqs(n)
    roar = cfilt(cnoise(n, rng, 100, 5500), h_peak(f, 240, 2, 9) * h_peak(f, 850, 2.5, 7) * h_peak(f, 3100, 3, 6))
    roar /= np.std(roar)
    flutter = 1 + 0.35 * cnoise(n, rng, 12, 45)
    x = roar * flutter + 0.7 * cnoise(n, rng, 40, 120)
    t = np.arange(n) / n
    x += 0.13 * np.sin(2 * np.pi * 4300 * t + 3 * plfo(n, rng, 20))
    return level(np.tanh(x * 0.8), -16)


def loop_scrape():
    n = int(1.5 * SR)
    rng = np.random.default_rng(8)
    f = freqs(n)
    imp = np.zeros(n)
    pos = rng.integers(0, n, 420)
    np.add.at(imp, pos, rng.standard_normal(420) * 14)
    x = imp + cnoise(n, rng, 600, 8000) * 0.6
    h = h_peak(f, 640, 9, 14) * h_peak(f, 1730, 14, 16) * h_peak(f, 3350, 12, 13) * h_hp(f, 250)
    x = cfilt(x, h)
    x /= np.std(x)
    x *= 1 + 0.45 * cnoise(n, rng, 4, 30)
    return level(np.tanh(x * 0.9), -17)


def loop_turbo():
    n = int(1.0 * SR)
    rng = np.random.default_rng(9)
    t = np.arange(n) / n
    ph = 3200 * t + 0.4 * plfo(n, rng, 12)
    x = np.sin(2 * np.pi * ph) + 0.25 * np.sin(4 * np.pi * ph + 1)
    f = freqs(n)
    x = x * 0.6 + cfilt(cnoise(n, rng, 1500, 8000), h_peak(f, 3200, 8, 14)) * 0.18
    return level(x, -19)


# ---------------------------------------------------------------- one-shots
def tl(dur):
    return np.arange(int(dur * SR)) / SR


def noise(t, rng, lo, hi, order=2):
    sos = butter(order, [lo, hi], "bandpass", fs=SR, output="sos")
    x = sosfilt(sos, rng.standard_normal(len(t)))
    return x / (np.std(x) + 1e-12)


def sweep(t, f0, f1, k):
    fr = f1 + (f0 - f1) * np.exp(-t * k)
    return np.sin(2 * np.pi * np.cumsum(fr) / SR)


def modes(t, rng, lst):
    x = np.zeros(len(t))
    for fr, dec, a in lst:
        x += a * np.sin(2 * np.pi * fr * t + rng.random() * 6) * np.exp(-t * dec)
    return x


def fx_click():
    t = tl(0.07)
    rng = np.random.default_rng(20)
    x = np.sin(2 * np.pi * 1900 * t) * np.exp(-t * 90) + 0.5 * np.sin(2 * np.pi * 950 * t) * np.exp(-t * 60)
    x += 0.15 * noise(t, rng, 3000, 9000) * np.exp(-t * 400)
    return peak(fade(x, 0.001, 0.01), -8)


def beep(f, dur, hold):
    t = tl(dur)
    env = np.where(t < hold, 1.0, np.exp(-(t - hold) * 18))
    x = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(4 * np.pi * f * t) + 0.18 * np.sin(6 * np.pi * f * t)
    x += 0.4 * np.sin(2 * np.pi * f * 1.004 * t)
    return fade(x * env, 0.004, 0.03)


def fx_shift():
    t = tl(0.22)
    rng = np.random.default_rng(21)
    x = noise(t, rng, 300, 6000) * np.exp(-t * 70)
    x += 2.5 * sweep(t, 190, 70, 30) * np.exp(-t * 28)
    t2 = np.maximum(t - 0.045, 0)
    x += 0.8 * noise(t, rng, 700, 3500) * np.exp(-t2 * 90) * (t > 0.045)
    return peak(fade(np.tanh(x * 0.9), 0.0008, 0.03), -3)


def fx_blowoff():
    t = tl(0.55)
    rng = np.random.default_rng(22)
    hiss = noise(t, rng, 1800, 9000) * 0.7 + noise(t, rng, 700, 2500) * 0.5
    rate = 34 * np.exp(-t * 1.6)
    flut = 0.62 + 0.38 * np.cos(2 * np.pi * np.cumsum(rate) / SR)
    x = hiss * flut * np.exp(-t * 7.5) * np.minimum(t / 0.012, 1)
    x += 0.5 * sweep(t, 2600, 900, 6) * np.exp(-t * 11) * np.minimum(t / 0.02, 1)
    return peak(fade(x, 0.002, 0.08), -6)


def fx_crackle():
    t = tl(1.0)
    rng = np.random.default_rng(23)
    x = np.zeros(len(t))
    at = 0.01
    while at < 0.8:
        i = int(at * SR)
        ln = int(0.05 * SR)
        tt = tl(0.05)[:ln]
        pop = noise(tt, rng, 150, 4500) * np.exp(-tt * rng.uniform(110, 220))
        pop += 2.0 * sweep(tt, rng.uniform(220, 400), 90, 60) * np.exp(-tt * 80)
        x[i:i + ln] += pop * rng.uniform(0.35, 1.0) * np.exp(-at * 1.8)
        at += rng.uniform(0.025, 0.13)
    for d, g in [(0.0047, -0.5), (0.0094, 0.25)]:
        k = int(d * SR)
        x[k:] += g * x[:-k].copy()
    return peak(fade(np.tanh(x * 0.8), 0.001, 0.1), -3)


def fx_nitro_start():
    t = tl(1.2)
    rng = np.random.default_rng(24)
    boom = sweep(t, 150, 34, 7) * np.exp(-t * 3.6) * np.minimum(t / 0.004, 1)
    crack = noise(t, rng, 500, 7000) * np.exp(-t * 45) * 0.45
    n1 = noise(t, rng, 200, 900)
    n2 = noise(t, rng, 900, 6000)
    m = np.clip(t / 0.45, 0, 1)
    whoosh = (n1 * (1 - m) + n2 * m) * np.minimum(t / 0.18, 1) * np.exp(-np.maximum(t - 0.3, 0) * 4.5) * 0.3
    return peak(fade(np.tanh(1.6 * (boom + crack * 0.6)) + whoosh, 0.001, 0.15), -1.5)


def fx_hit(big):
    t = tl(1.1 if big else 0.35)
    rng = np.random.default_rng(25 + big)
    x = 2.2 * sweep(t, 140 if big else 190, 45 if big else 80, 18) * np.exp(-t * (9 if big else 22))
    x += noise(t, rng, 120, 5000) * np.exp(-t * (16 if big else 45))
    ml = [(317, 14, 0.5), (523, 18, 0.4), (887, 22, 0.35), (1431, 30, 0.25), (2290, 36, 0.18)]
    if not big:
        ml = [(f * 1.3, d * 1.8, a * 0.6) for f, d, a in ml]
    x += modes(t, rng, ml)
    if big:
        x += noise(t, rng, 300, 2500) * np.exp(-t * 6) * 0.35 * (1 + noise(t, rng, 20, 80) * 0.5)
        for _ in range(70):          # flying glass and trim
            at = 0.03 + rng.random() ** 1.7 * 0.75
            tt = np.maximum(t - at, 0)
            x += (t >= at) * np.sin(2 * np.pi * rng.uniform(2500, 9000) * tt) * np.exp(-tt * 120) * rng.uniform(0.05, 0.3) * (1 - at)
    return peak(fade(np.tanh(x * 0.75), 0.0008, 0.08), -1.5 if big else -5)


def fx_land():
    t = tl(0.5)
    rng = np.random.default_rng(27)
    x = 2.0 * sweep(t, 110, 42, 14) * np.exp(-t * 11)
    x += noise(t, rng, 80, 900) * np.exp(-t * 24) * 0.9
    x += noise(t, rng, 1200, 6000) * np.exp(-np.maximum(t - 0.02, 0) * 14) * 0.18 * (t > 0.02)
    x += modes(t, rng, [(233, 20, 0.3), (610, 28, 0.15)])
    return peak(fade(np.tanh(x * 0.8), 0.002, 0.08), -3)


def note_hz(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


def bell(t, m, dec):
    f = note_hz(m)
    x = np.sin(2 * np.pi * f * t + 1.4 * np.exp(-t * 9) * np.sin(4 * np.pi * f * t))
    x += 0.3 * np.sin(2 * np.pi * f * 3.0 * t) * np.exp(-t * 14)
    return x * np.exp(-t * dec) * np.minimum(t / 0.003, 1)


def jingle(dur, notes, saw_amp):
    out = np.zeros(int(dur * SR))
    for at, m, ln, a in notes:
        t = tl(ln)
        x = bell(t, m, 3.2 / ln) + saw_amp * lp(saw(note_hz(m), len(t)), 3000) * np.exp(-t * 3.0 / ln) * np.minimum(t / 0.01, 1)
        x = fade(x * a, 0.002, 0.05)
        i = int(at * SR)
        j = min(len(out), i + len(x))
        out[i:j] += x[: j - i]
    for d, g in [(0.11, 0.22), (0.19, 0.14), (0.29, 0.08)]:
        k = int(d * SR)
        out[k:] += g * out[:-k].copy()
    return fade(out, 0.001, 0.2)


def fx_win():
    n = [(0.0, 64, 0.35, 0.8), (0.13, 68, 0.35, 0.8), (0.26, 71, 0.35, 0.8), (0.39, 76, 0.5, 0.9)]
    for m in (64, 68, 71, 76, 80):
        n.append((0.62, m, 1.5, 0.55))
    n.append((0.62, 40, 1.4, 0.9))
    return peak(jingle(2.4, n, 0.45), -3)


def fx_lose():
    n = [(0.0, 71, 0.45, 0.8), (0.22, 67, 0.45, 0.8), (0.44, 64, 0.5, 0.8)]
    for m in (48, 55, 60, 63):
        n.append((0.72, m, 1.2, 0.55))
    return peak(jingle(2.0, n, 0.2), -5)


def fx_lap():
    n = [(0.0, 83, 0.35, 0.8), (0.09, 88, 0.6, 1.0)]
    return peak(jingle(0.85, n, 0.0), -5)


# ---------------------------------------------------------------- stage 2: nitro levels, events, rain
def swept_noise(t, rng, f0, f1, secs):
    """band noise whose centre glides from f0 to f1 (crossfaded fixed bands)"""
    u = np.clip(t / secs, 0, 1)
    cents = f0 * (f1 / f0) ** (np.arange(5) / 4.0)
    x = np.zeros(len(t))
    for k, c in enumerate(cents):
        x += noise(t, rng, c * 0.7, min(c * 1.4, 18000)) * np.clip(1 - np.abs(u * 4 - k), 0, 1)
    return x


def fx_nitro_perfect():
    t = tl(0.8)
    rng = np.random.default_rng(60)
    ding = bell(t, 88, 7.0) * 0.5 + bell(np.maximum(t - 0.07, 0), 95, 6.0) * 0.45 * (t >= 0.07)
    rush = swept_noise(t, rng, 500, 6000, 0.35) * np.minimum(t / 0.08, 1) * np.exp(-np.maximum(t - 0.2, 0) * 6) * 0.28
    thump = sweep(t, 170, 60, 14) * np.exp(-t * 9) * 0.7
    return peak(fade(np.tanh(ding + rush + thump), 0.002, 0.12), -3)


def fx_nitro_storm():
    t = tl(1.5)
    rng = np.random.default_rng(61)
    boom = sweep(t, 190, 28, 6) * np.exp(-t * 2.6) * np.minimum(t / 0.004, 1) * 1.5
    crack = noise(t, rng, 300, 9000) * np.exp(-t * 30) * 0.7
    jet = swept_noise(t, rng, 250, 7000, 0.7) * np.minimum(t / 0.1, 1) * np.exp(-np.maximum(t - 0.55, 0) * 3.5) * 0.35
    ph = np.cumsum(220 * 2 ** (np.clip(t / 0.6, 0, 1) * 2.4)) / SR
    whine = (np.sin(2 * np.pi * ph) + 0.5 * np.sin(2 * np.pi * ph * 1.505)) * np.minimum(t / 0.15, 1) * np.exp(-np.maximum(t - 0.5, 0) * 4) * 0.3
    zap = sum(bell(t, m, 3.5) for m in (76, 83, 88)) * 0.13
    return peak(fade(np.tanh(1.3 * (boom + crack)) + jet + whine + zap, 0.001, 0.2), -1.5)


def fx_nitro_miss():
    t = tl(0.4)
    rng = np.random.default_rng(62)
    x = np.zeros(len(t))
    for at, f in ((0.0, 196.0), (0.13, 147.0)):
        tt = np.maximum(t - at, 0)
        x += np.sign(np.sin(2 * np.pi * f * tt)) * np.exp(-tt * 18) * (t >= at) * np.minimum(tt / 0.003, 1) * 0.5
    x = lp(x, 1500) + noise(t, rng, 2000, 6000) * np.exp(-t * 14) * 0.08
    return peak(fade(x, 0.002, 0.05), -7)


def fx_bottle():
    t = tl(0.55)
    rng = np.random.default_rng(63)
    x = np.zeros(len(t))
    for i, m in enumerate((81, 85, 88, 93)):
        at = i * 0.045
        x += bell(np.maximum(t - at, 0), m, 11.0) * (t >= at) * 0.4
    x += noise(t, rng, 3000, 11000) * np.exp(-t * 9) * 0.12 * np.minimum(t / 0.02, 1)
    return peak(fade(x, 0.002, 0.08), -5)


def fx_trick():
    t = tl(1.0)
    rng = np.random.default_rng(64)
    whoosh = swept_noise(t, rng, 3500, 300, 0.4) * np.sin(np.pi * np.clip(t / 0.4, 0, 1)) * 0.35
    x = whoosh
    for i, m in enumerate((72, 76, 79, 84)):
        at = 0.18 + i * 0.06
        x += bell(np.maximum(t - at, 0), m, 6.0) * (t >= at) * 0.3
    return peak(fade(x, 0.005, 0.15), -4)


def fx_wreck():
    t = tl(1.7)
    rng = np.random.default_rng(65)
    x = 2.4 * sweep(t, 130, 32, 9) * np.exp(-t * 4.5)
    x += noise(t, rng, 100, 7000) * np.exp(-t * 9)
    x += modes(t, rng, [(211, 7, 0.5), (389, 8, 0.45), (641, 10, 0.4), (1013, 13, 0.3), (1777, 18, 0.2)])
    # the body tumbling: repeated smaller impacts
    for at, a in ((0.22, 0.8), (0.41, 0.6), (0.66, 0.45), (0.93, 0.3)):
        tt = np.maximum(t - at, 0)
        x += (t >= at) * a * (noise(t, rng, 200, 4000) * np.exp(-tt * 28) + 1.5 * sweep(tt, 120, 55, 20) * np.exp(-tt * 18))
    x += noise(t, rng, 500, 3000) * np.exp(-t * 3) * 0.3 * (1 + 0.6 * noise(t, rng, 15, 60))
    for _ in range(110):
        at = 0.02 + rng.random() ** 1.5 * 1.2
        tt = np.maximum(t - at, 0)
        x += (t >= at) * np.sin(2 * np.pi * rng.uniform(2200, 9500) * tt) * np.exp(-tt * 110) * rng.uniform(0.04, 0.3) * max(0.0, 1 - at / 1.4)
    return peak(fade(np.tanh(x * 0.8), 0.0008, 0.2), -1.5)


def fx_knock():
    t = tl(0.75)
    rng = np.random.default_rng(66)
    x = 2.0 * sweep(t, 210, 55, 16) * np.exp(-t * 10) + noise(t, rng, 300, 6000) * np.exp(-t * 35)
    x += modes(t, rng, [(466, 9, 0.35), (699, 10, 0.3)])
    # short rising two-note reward
    for at, m in ((0.09, 76), (0.19, 83)):
        x += bell(np.maximum(t - at, 0), m, 7.0) * (t >= at) * 0.55
    return peak(fade(np.tanh(x * 0.8), 0.001, 0.12), -2)


def fx_eliminated():
    n = [(0.0, 64, 0.35, 0.8), (0.2, 63, 0.35, 0.8), (0.4, 58, 0.8, 0.9), (0.4, 46, 0.9, 0.8)]
    return peak(jingle(1.4, n, 0.55), -4)


def fx_join():
    return peak(jingle(0.55, [(0.0, 74, 0.25, 0.8), (0.1, 81, 0.4, 0.9)], 0.0), -8)


def fx_chat():
    t = tl(0.2)
    x = np.sin(2 * np.pi * np.cumsum(520 + 700 * np.clip(t / 0.06, 0, 1)) / SR) * np.exp(-t * 28) * np.minimum(t / 0.004, 1)
    return peak(fade(x, 0.002, 0.03), -9)


def loop_rain():
    n = int(3.0 * SR)
    rng = np.random.default_rng(67)
    f = freqs(n)
    hiss = cnoise(n, rng, 900, 7000) * (1 + 0.12 * plfo(n, rng, 7))
    body = cnoise(n, rng, 150, 900)
    drops = np.zeros(n)
    ln = int(0.012 * SR)
    tt = np.arange(ln) / SR
    for _ in range(1100):
        i = rng.integers(0, n)
        fr = rng.uniform(1500, 6500)
        drops[(i + np.arange(ln)) % n] += np.sin(2 * np.pi * fr * tt) * np.exp(-tt * 500) * rng.random() ** 3
    x = 0.55 * hiss + 0.4 * body + drops * 1.8
    x = cfilt(x, h_lp(f, 9000) * h_hp(f, 120))
    return level(x, -21)


def make_fx():
    for name, fn in [("skid", loop_skid), ("wind", loop_wind), ("nitro", loop_nitro), ("scrape", loop_scrape),
                     ("turbo", loop_turbo), ("rain", loop_rain)]:
        save(name, fn())
    shots = {
        "click": fx_click(), "count": peak(beep(660, 0.36, 0.14), -6), "go": peak(beep(1320, 0.8, 0.4), -4),
        "shift": fx_shift(), "blowoff": fx_blowoff(), "crackle": fx_crackle(), "nitro_start": fx_nitro_start(),
        "hit_small": fx_hit(False), "hit_big": fx_hit(True), "land": fx_land(), "win": fx_win(),
        "lose": fx_lose(), "lap": fx_lap(),
        "nitro_perfect": fx_nitro_perfect(), "nitro_storm": fx_nitro_storm(), "nitro_miss": fx_nitro_miss(),
        "bottle": fx_bottle(), "trick": fx_trick(), "wreck": fx_wreck(), "knock": fx_knock(),
        "eliminated": fx_eliminated(), "join": fx_join(), "chat": fx_chat(),
    }
    for k, v in shots.items():
        v = v - np.mean(v)
        save(k, fade(v, 0.0005, 0.004))


# ---------------------------------------------------------------- music instruments
def blep(p, d):
    y = np.zeros_like(p)
    a = p < d
    q = p[a] / d
    y[a] = q + q - q * q - 1
    b = p > 1 - d
    q = (p[b] - 1) / d
    y[b] = q * q + q + q + 1
    return y


def saw(f, n, phase=0.0):
    d = f / SR
    p = (phase + d * np.arange(n)) % 1.0
    return 2 * p - 1 - blep(p, d)


def square(f, n, pw=0.5, phase=0.0):
    return 0.5 * (saw(f, n, phase) - saw(f, n, phase + pw))


def lp(x, fc, order=2):
    b, a = butter(order, min(fc, SR * 0.45), "low", fs=SR)
    return lfilter(b, a, x)


def hp(x, fc, order=2):
    b, a = butter(order, fc, "high", fs=SR)
    return lfilter(b, a, x)


class Song:
    def __init__(self, bpm, bars):
        self.step = 60.0 / bpm / 4.0 * SR        # sixteenth note, in samples
        self.n = int(round(self.step * 16 * bars))
        self.bus = {}

    def add(self, bus, step, x, gain=1.0, pan=0.0):
        """Mix at a sixteenth position; tails wrap to the start so the song loops."""
        b = self.bus.setdefault(bus, np.zeros((self.n, 2)))
        i = (int(round(step * self.step)) + np.arange(len(x))) % self.n
        b[i, 0] += x * gain * min(1.0, 1.0 - pan)
        b[i, 1] += x * gain * min(1.0, 1.0 + pan)

    def dur(self, steps):
        return int(steps * self.step)


def kick():
    t = tl(0.38)
    rng = np.random.default_rng(40)
    x = sweep(t, 165, 46, 30) * np.exp(-t * 8.5)
    x += 0.25 * noise(t, rng, 1500, 8000) * np.exp(-t * 280)
    return fade(np.tanh(x * 2.0), 0.0008, 0.05)


def snare(seed=41):
    t = tl(0.28)
    rng = np.random.default_rng(seed)
    x = noise(t, rng, 900, 9000) * np.exp(-t * 20) * 0.6
    x += sweep(t, 260, 180, 40) * np.exp(-t * 22)
    for d in (0.0, 0.011, 0.023):  # clap layer
        tt = np.maximum(t - d, 0)
        x += 0.3 * noise(t, rng, 900, 3500) * np.exp(-tt * 80) * (t >= d)
    return fade(np.tanh(x), 0.0008, 0.04)


def hat(open_=False, seed=42):
    t = tl(0.24 if open_ else 0.06)
    rng = np.random.default_rng(seed)
    x = noise(t, rng, 7000, 15000) * np.exp(-t * (14 if open_ else 85))
    return fade(x * 0.35, 0.0008, 0.01)


def crash():
    t = tl(2.2)
    rng = np.random.default_rng(43)
    x = noise(t, rng, 3000, 14000) * np.exp(-t * 2.2) * 0.35
    x += sweep(t, 90, 30, 4) * np.exp(-t * 3)
    return fade(x, 0.001, 0.3)


def tom(m):
    t = tl(0.25)
    f = note_hz(m)
    return fade(sweep(t, f * 1.6, f, 30) * np.exp(-t * 13), 0.001, 0.04)


def riser(n):
    rng = np.random.default_rng(44)
    u = np.arange(n) / n
    w = rng.standard_normal(n)
    x = np.zeros(n)
    bands = [(300, 900), (900, 2500), (2500, 6000), (6000, 12000)]
    for k, (a, b) in enumerate(bands):
        sos = butter(2, [a, b], "bandpass", fs=SR, output="sos")
        x += sosfilt(sos, w) * np.clip(1 - np.abs(u * 3.6 - k), 0, 1)
    ph = np.cumsum(180 * 2 ** (u * 3)) / SR
    x = x * u ** 2 + 0.18 * np.sin(2 * np.pi * ph) * u ** 3
    return fade(x, 0.01, 0.02)


def env(n, a, d, s, r):
    t = np.arange(n) / SR
    e = np.where(t < a, t / a, s + (1 - s) * np.exp(-np.maximum(t - a, 0) / d))
    k = min(n, max(1, int(r * SR)))
    e[-k:] *= np.linspace(1, 0, k)
    return e


def bass_note(m, n, bright):
    f = note_hz(m)
    raw = saw(f, n) + 0.6 * square(f * 1.006, n, 0.5, 0.3)
    e = env(n, 0.003, 0.09, 0.0, 0.01)
    x = lp(raw, 260) * (1 - e) + lp(raw, 260 + 1800 * bright) * e
    x += 0.9 * np.sin(2 * np.pi * f * np.arange(n) / SR)
    return np.tanh(x * 0.9) * env(n, 0.004, 0.3, 0.75, 0.02)


def arp_note(m, n, cutoff):
    f = note_hz(m)
    x = square(f, n, 0.3) + 0.5 * saw(f * 1.004, n, 0.5)
    return lp(x, cutoff) * env(n, 0.002, 0.07, 0.12, 0.015)


def pad_chord(ms, n, cutoff, seed):
    rng = np.random.default_rng(seed)
    out = [np.zeros(n), np.zeros(n)]
    for m in ms:
        for j, det in enumerate((-0.09, -0.03, 0.04, 0.10)):
            out[j % 2] += saw(note_hz(m + det), n, rng.random())
    a = min(0.35, n / SR * 0.3)
    e = env(n, a, 10.0, 1.0, min(0.4, n / SR * 0.3))
    return [hp(lp(c, cutoff), 180) * e / len(ms) for c in out]


def lead_note(m, n):
    t = np.arange(n) / SR
    f = note_hz(m)
    vib = 1 + 0.006 * np.sin(2 * np.pi * 5.6 * t) * np.clip((t - 0.15) * 6, 0, 1)
    glide = 2 ** (-0.6 / 12 * np.exp(-t * 45))
    x = np.zeros(n)
    for det, a in ((-0.08, 0.7), (0.0, 1.0), (0.09, 0.7)):
        d = note_hz(m + det) * vib * glide / SR
        p = np.cumsum(d) % 1.0
        x += a * (2 * p - 1 - blep(p, f / SR))
    p = np.cumsum(f * 0.5 * vib / SR) % 1.0
    x += 0.5 * np.where(p < 0.5, 1.0, -1.0)
    return lp(x, 4200) * env(n, 0.008, 0.25, 0.65, 0.05)


def echo(x, delay, fb, taps, tone):
    """Ping-pong delay, circular."""
    y = np.zeros_like(x)
    src = x.copy()
    for k in range(1, taps + 1):
        src = src[:, ::-1]
        y += np.roll(src, int(delay * k), axis=0) * fb ** k
    for c in range(2):
        y[:, c] = cfilt(y[:, c], h_lp(freqs(len(x)), tone) * h_hp(freqs(len(x)), 300))
    return y


def reverb(x, secs, seed):
    rng = np.random.default_rng(seed)
    n = len(x)
    ln = int(secs * SR)
    y = np.zeros_like(x)
    for c in range(2):
        ir = np.zeros(n)
        ir[:ln] = rng.standard_normal(ln) * np.exp(-np.arange(ln) / SR * 6.0 / secs)
        ir[: int(0.012 * SR)] = 0
        ir = lp(hp(ir, 350), 5500)
        ir /= np.sqrt(np.sum(ir ** 2))
        y[:, c] = np.fft.irfft(np.fft.rfft(x[:, c]) * np.fft.rfft(ir), n)
    return y


def pump(song, kicks, depth):
    g = np.ones(song.n)
    ln = int(0.26 * SR)
    shape = 1 - depth * (1 - np.linspace(0, 1, ln)) ** 2
    att = int(0.004 * SR)
    shape[:att] = np.linspace(1, shape[att], att)
    for s in kicks:
        i = (int(round(s * song.step)) + np.arange(ln)) % song.n
        g[i] = np.minimum(g[i], shape)
    return g[:, None]


def master(mix, target_rms_db, peak_db):
    f = freqs(len(mix))
    out = np.stack([cfilt(mix[:, c], h_hp(f, 32, 4) * h_lp(f, 16000, 4)) for c in range(2)], 1)
    out /= np.sqrt(np.mean(out ** 2))
    out = np.tanh(out * db(target_rms_db) * 1.25) / 1.25
    out -= np.mean(out, axis=0)
    return out * min(1.0, db(peak_db) / np.max(np.abs(out)))


# ---------------------------------------------------------------- race track, 132 BPM, E minor
def make_race():
    bars = 40
    s = Song(132, bars)
    # root (bass), chord tones: Em  C  Am  B  - two bars each
    prog = [(28, [52, 55, 59, 64]), (24, [48, 52, 55, 60]), (33, [57, 60, 64, 69]), (35, [54, 59, 63, 66])]
    k, sn, hc, ho, cr = kick(), snare(), hat(False), hat(True), crash()
    hc2 = hat(False, 52)
    kicks = []
    # section per bar: intro 0-7, build 8-15, drop 16-23, break 24-31, finale 32-39
    hook_a = [(0, 76, 3), (3, 79, 3), (6, 83, 2), (8, 81, 4), (12, 79, 2), (14, 78, 2),
              (16, 79, 6), (22, 76, 2), (24, 71, 4), (28, 74, 4)]
    hook_b = [(0, 81, 3), (3, 84, 3), (6, 88, 2), (8, 86, 4), (12, 84, 2), (14, 83, 2),
              (16, 83, 3), (19, 87, 3), (22, 90, 2), (24, 87, 4), (28, 83, 2), (30, 78, 2)]
    for bar in range(bars):
        b0 = bar * 16
        root, chord = prog[(bar // 2) % 4]
        sec = bar // 8
        inbar = bar % 8
        # drums
        if sec == 0:
            ks = [0, 8] if inbar < 4 else [0, 4, 8, 12]
        elif sec == 1:
            ks = [0, 4, 8, 12] if bar != 15 else [0, 4]
        elif sec in (2, 4):
            ks = [0, 4, 8, 12] + ([14] if bar % 2 else [])
        else:
            ks = [] if inbar < 4 else ([0, 10] if inbar < 7 else [0, 4, 8, 12])
        for q in ks:
            s.add("drum", b0 + q, k, 0.95)
            kicks.append(b0 + q)
        if sec in (1, 2, 4) and bar != 15:
            for q in (4, 12):
                s.add("drum", b0 + q, sn, 0.62)
        if sec == 3 and 4 <= inbar < 7:
            s.add("drum", b0 + 8, sn, 0.5)
        if sec in (2, 4):
            for q in range(16):
                if q % 4 == 2:
                    s.add("drum", b0 + q, ho, 0.55, 0.25)
                else:
                    s.add("drum", b0 + q, hc if q % 2 == 0 else hc2, 0.5 if q % 4 == 0 else 0.32, -0.3)
        elif sec == 1 or (sec == 0 and inbar >= 2) or (sec == 3 and inbar >= 4):
            for q in range(0, 16, 2):
                s.add("drum", b0 + q, hc, 0.5 if q % 4 == 2 else 0.3, -0.25)
        # fills and section marks
        if bar == 15:  # snare roll into the drop
            for i, q in enumerate([0, 2, 4, 6, 8, 9, 10, 11, 12, 12.5, 13, 13.5, 14, 14.5, 15, 15.5]):
                s.add("drum", b0 + q, sn, 0.22 + 0.03 * i)
        if bar in (7, 23, 31, 39):
            for q, m in [(10, 55), (11, 55), (12, 50), (13, 50), (14, 45), (15, 43)]:
                s.add("drum", b0 + q, tom(m), 0.55 if bar != 7 else 0.35, (13 - q) * 0.12)
        if bar in (0, 16, 24, 32):
            s.add("fx", b0, cr, 0.6 if bar != 0 else 0.4)
        # bass
        if sec in (2, 4):
            pat = [(0, 0), (2, 0), (3, 12), (6, 0), (7, 0), (8, 0), (10, 12), (11, 0), (14, 7), (15, 12)]
            for q, iv in pat:
                s.add("bass", b0 + q, bass_note(root + 12 + iv if root < 30 else root + iv, s.dur(1.5 if q % 8 == 0 else 1), 1.0), 0.55)
        elif sec == 1:
            for q in range(0, 16, 2):
                m = root + 12 if root < 30 else root
                s.add("bass", b0 + q, bass_note(m, s.dur(1.6), 0.2 + 0.8 * (bar - 8 + q / 16) / 8), 0.5)
        elif sec == 0 and inbar >= 4:
            m = root + 12 if root < 30 else root
            for q in (2, 6, 10, 14):
                s.add("bass", b0 + q, bass_note(m, s.dur(1.8), 0.15), 0.45)
        elif sec == 3 and inbar % 2 == 0:
            m = root + 12 if root < 30 else root
            s.add("bass", b0, bass_note(m, s.dur(30), 0.1), 0.35)
        # arpeggio
        order = [0, 1, 2, 3, 2, 1, 3, 2, 0, 2, 1, 3, 2, 3, 1, 2]
        cut = {0: 700 + 250 * inbar, 1: 2000 + 500 * inbar, 2: 5000, 3: 1400 + 450 * inbar, 4: 6000}[sec]
        for q in range(16):
            m = chord[order[q]] + (12 if sec in (1, 2, 4) else 0) + (12 if sec == 4 and q % 8 >= 6 else 0)
            gain = {0: 0.20, 1: 0.19, 2: 0.14, 3: 0.17, 4: 0.14}[sec]
            s.add("arp", b0 + q, arp_note(m, s.dur(1.0), cut), gain * (1.25 if q % 4 == 0 else 1.0), 0.35 * (-1) ** q)
        # pads / stabs
        if sec in (0, 1, 3) and bar % 2 == 0:
            p = pad_chord(chord, s.dur(32), 900 if sec == 0 else (2200 if sec == 1 else 2800), 60 + bar)
            g = 0.22 if sec != 3 else 0.34
            s.add("pad", b0, p[0], g, -0.6)
            s.add("pad", b0, p[1], g, 0.6)
        elif sec in (2, 4):
            p = pad_chord(chord, s.dur(2), 4500, 60 + bar % 8)
            for q in (2, 6, 10, 14):
                s.add("pad", b0 + q, p[0], 0.24, -0.7)
                s.add("pad", b0 + q, p[1], 0.24, 0.7)
    # leads: hook on the drops, a slower answer in the break
    for start, gain, octv in ((16, 0.17, 0), (32, 0.18, 0)):
        for rep in range(4):
            hook = hook_a if rep % 2 == 0 else hook_b
            if rep == 0 or rep == 2:
                hook = hook_a
            else:
                # second half sits on Am-B, the answering phrase
                hook = hook_b
            for q, m, ln in hook:
                at = (start + rep * 2) * 16 + q
                s.add("lead", at, lead_note(m + octv, s.dur(ln * 0.95)), gain)
                if start == 32:
                    s.add("lead", at, lead_note(m - 12, s.dur(ln * 0.95)), gain * 0.55, -0.4)
    for bar, m, ln, q in [(24, 71, 12, 0), (24, 74, 4, 12), (25, 76, 16, 0), (26, 72, 12, 0), (26, 74, 4, 12),
                          (27, 76, 16, 0), (28, 76, 8, 0), (28, 81, 8, 8), (29, 84, 16, 0), (30, 83, 12, 0),
                          (30, 81, 4, 12), (31, 78, 14, 0)]:
        s.add("lead", bar * 16 + q, lead_note(m, s.dur(ln)), 0.11)
    s.add("fx", 14 * 16, riser(s.dur(32)), 0.42)
    s.add("fx", 30 * 16, riser(s.dur(32)), 0.36)
    s.add("fx", 38 * 16, riser(s.dur(32)), 0.22)

    duck = pump(s, kicks, 0.65)
    z = np.zeros((s.n, 2))
    bus = lambda name: s.bus.get(name, z)
    lead = bus("lead") + echo(bus("lead"), s.step * 3, 0.42, 4, 3500)
    arp = bus("arp") + echo(bus("arp"), s.step * 3, 0.35, 3, 3000)
    send = lead * 0.5 + bus("pad") * 0.6 + arp * 0.35 + bus("drum") * 0.06
    mix = (bus("drum") * 0.9 + bus("bass") * duck * 0.8 + (arp + bus("pad")) * duck + lead * (0.5 + 0.5 * duck)
           + bus("fx") * 0.8 + reverb(send, 1.6, 70) * 0.28 * (0.4 + 0.6 * duck))
    return master(mix, -14.0, -2.0)


# ---------------------------------------------------------------- menu loop, 96 BPM
def make_menu():
    bars = 20
    s = Song(96, bars)
    prog = [(40, [55, 59, 62, 66]), (36, [52, 55, 59, 64]), (43, [54, 59, 62, 67]), (38, [54, 57, 62, 64]),
            (40, [55, 59, 64, 67])]
    k, sn, hc = kick(), snare(55), hat(False, 56)
    kicks = []
    rng = np.random.default_rng(80)
    for bar in range(bars):
        b0 = bar * 16
        root, chord = prog[(bar // 4) % 5]
        if bar % 2 == 0:
            p = pad_chord(chord, s.dur(36), 1500, 90 + bar // 4)
            s.add("pad", b0, p[0], 0.34, -0.6)
            s.add("pad", b0, p[1], 0.34, 0.6)
        for q, ln, iv in [(0, 6, 0), (7, 2, 0), (10, 5, 12 if bar % 2 else 7)]:
            s.add("bass", b0 + q, bass_note(root + iv, s.dur(ln), 0.12), 0.38)
        for i, q in enumerate(range(0, 16, 2)):
            m = chord[[0, 2, 1, 3, 2, 3, 1, 2][i]] + 12
            s.add("arp", b0 + q, arp_note(m, s.dur(1.6), 1600 + 900 * np.sin(bar / 20 * 2 * np.pi)), 0.11, 0.45 * (-1) ** i)
        if bar >= 4:
            for q in (0, 10):
                s.add("drum", b0 + q, lp(k, 2500), 0.55)
                kicks.append(b0 + q)
            s.add("drum", b0 + 8, sn, 0.28)
            for q in range(2, 16, 4):
                s.add("drum", b0 + q, hc, 0.35, 0.3)
        if bar >= 8 and bar % 2 == 0:
            for q, idx in [(0, 3), (6, 2), (12, 1)]:
                m = chord[idx] + 24
                t = tl(1.6)
                s.add("bell", b0 + q, fade(bell(t, m, 3.0), 0.002, 0.2), 0.09, rng.uniform(-0.4, 0.4))
    duck = pump(s, kicks, 0.35)
    z = np.zeros((s.n, 2))
    bus = lambda name: s.bus.get(name, z)
    arp = bus("arp") + echo(bus("arp"), s.step * 3, 0.4, 4, 2800)
    bl = bus("bell") + echo(bus("bell"), s.step * 6, 0.45, 4, 4000)
    mix = (bus("drum") * 0.75 + bus("bass") * duck * 0.8 + (bus("pad") + arp) * duck + bl
           + reverb(bus("pad") * 0.6 + arp * 0.6 + bl, 2.4, 71) * 0.34)
    return master(mix, -17.5, -3.0)


def make_music():
    save_ogg("music_race", make_race(), 3.0)
    save_ogg("music_menu", make_menu(), 2.5)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    what = sys.argv[1:] or ["engine", "fx", "music"]
    for w in what:
        {"engine": make_engine, "fx": make_fx, "music": make_music}[w]()
        print("done", w)
