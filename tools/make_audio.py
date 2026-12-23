#!/usr/bin/env python3
"""Builds every sound of Ultimate Street Racing into assets/audio.

    python3 tools/make_audio.py [engine] [tyre] [fx] [music]      # default: all

Engines, backfires and tyre squeal are cut from real CC0 recordings (see CREDITS.md). They are read
from $USR_REC (default /home/claude/tools/rec). Everything else is synthesised here.
Loops are built circularly (FFT-domain filters, modulo placement), so the last sample flows into
the first one by construction.
"""
import os
import subprocess
import sys
import wave

import numpy as np
from scipy.signal import butter, lfilter, sosfilt

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio")
REC = os.environ.get("USR_REC", "/home/claude/tools/rec")
CT = "cabin-tones/recordings/"
MR = "mellow-road/public/sounds/"


def db(x):
    return 10.0 ** (x / 20.0)


def rms_db(x):
    return 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-12)


def load_rec(path):
    b = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(REC, path), "-ac", "1", "-ar", str(SR),
                        "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(b, np.float32).astype(float)


# ---------------------------------------------------------------- circular filters
def freqs(n):
    return np.fft.rfftfreq(n, 1.0 / SR)


def cfilt(x, h):
    return np.fft.irfft(np.fft.rfft(x) * h, len(x))


def h_lp(f, fc, order=2):
    return 1.0 / np.sqrt(1.0 + (f / fc) ** (2 * order))


def h_hp(f, fc, order=2):
    r = (f / fc) ** order
    return r / np.sqrt(1.0 + r * r)


def h_peak(f, fc, q, gain_db):
    s = 1j * f / fc
    return (s * s + s * db(gain_db) / q + 1.0) / (s * s + s / q + 1.0)


def cnoise(n, rng, lo, hi, order=2):
    f = freqs(n)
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
def level(x, target_rms_db, peak_db=-1.5):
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
    x = np.atleast_2d(x.T).T
    rng = np.random.default_rng(1)
    d = (rng.random(x.shape) - rng.random(x.shape)) / 32767.0
    i = np.clip(np.round((x + d * 0.5) * 32767), -32767, 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(x.shape[1])
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(i.tobytes())


def save(name, x, q=4.0):
    """OGG Vorbis (exact sample length, so loops stay loops)."""
    tmp = os.path.join(OUT, "_tmp.wav")
    write_wav(tmp, x)
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(q),
                    "-map_metadata", "-1", "-fflags", "+bitexact", os.path.join(OUT, name + ".ogg")], check=True)
    os.remove(tmp)


# ================================================================ engines
# recording -> (file, cylinders, rpm of the loop; checked against its dominant engine order)
RECS = {
    "v10a_idle": (CT, 10, 1602), "v10a_rev": (CT, 10, 3735),
    "v8f_idle": (CT, 8, 1087), "v8f_rev": (CT, 8, 1657), "v8f_hi": (CT, 8, 4342),
    "v8x57_idle": (CT, 8, 805), "v8x57_rev": (CT, 8, 1444), "v8xbb_rev": (CT, 8, 2265),
    "i6_idle": (MR, 6, 757), "i6t_rev": (MR, 6, 3530),
    "190e_off_idle": (CT, 4, 1029), "190e_off_mid": (CT, 4, 2432), "190e_off_high": (CT, 4, 6297),
    "190e_on_mid": (CT, 4, 2556), "190e_on_high": (CT, 4, 6205),
    "f4t_idle": (CT, 4, 722), "f4_rev": (CT, 4, 5475),
    "f1_v6_a": (CT, 6, 3768), "f1_v6_b": (CT, 6, 5715), "f1_v6_c": (CT, 6, 7037),
    "f1_v8_a": (CT, 8, 7141), "f1_v8_b": (CT, 8, 8048),
}
# set -> [(loop rpm, on-load source, off-load source or None = derived from the on loop)]
# scripts/audio/car_audio.gd holds the same rpm lists.
SETS = {
    "v10": [(1602, "v10a_idle", None), (2400, "v10a_idle", None), (3735, "v10a_rev", None),
            (5500, "v10a_rev", None), (7600, "v10a_rev", None)],
    "v8f": [(1087, "v8f_idle", None), (1657, "v8f_rev", None), (2600, "v8f_rev", None),
            (4342, "v8f_hi", None), (6000, "v8f_hi", None), (7800, "v8f_hi", None)],
    "v8m": [(805, "v8x57_idle", None), (1100, "v8x57_idle", None), (1500, "v8x57_rev", None),
            (2265, "v8xbb_rev", None), (3300, "v8xbb_rev", None), (4900, "v8xbb_rev", None)],
    "i6t": [(760, "i6_idle", None), (1150, "i6_idle", None), (1750, "i6t_rev", None), (2500, "i6t_rev", None),
            (3530, "i6t_rev", None), (4900, "i6t_rev", None), (6600, "i6t_rev", None)],
    "i4": [(1030, "190e_off_idle", "190e_off_idle"), (1650, "190e_on_mid", "190e_off_mid"),
           (2550, "190e_on_mid", "190e_off_mid"), (3900, "190e_on_mid", "190e_off_mid"),
           (6200, "190e_on_high", "190e_off_high")],
    "f4": [(722, "f4t_idle", None), (1100, "f4t_idle", None), (1700, "f4t_idle", None), (2600, "f4_rev", None),
           (3800, "f4_rev", None), (5475, "f4_rev", None)],
    "f1v6": [(2700, "f1_v6_a", None), (3768, "f1_v6_a", None), (5715, "f1_v6_b", None),
             (7037, "f1_v6_c", None), (9400, "f1_v6_c", None)],
    "f1v8": [(3700, "f1_v8_a", None), (5200, "f1_v8_a", None), (7141, "f1_v8_a", None),
             (8048, "f1_v8_b", None), (10500, "f1_v8_b", None)],
}
RANGE = {"v10": (1400, 8500), "v8f": (1050, 8500), "v8m": (800, 6400), "i6t": (800, 7400),
         "i4": (950, 7500), "f4": (750, 7200), "f1v6": (3000, 11500), "f1v8": (3800, 12500)}

# third-octave band centres used for timbre matching
BANDS = 31.5 * 2 ** (np.arange(0, 28) / 3.0)


def envelope(x, width=0.33):
    """Smooth spectral envelope (dB) of a signal, on the rfft bins of x."""
    f = freqs(len(x))
    p = np.abs(np.fft.rfft(x)) ** 2
    cs = np.concatenate([[0.0], np.cumsum(p)])
    lo = np.searchsorted(f, f * 2 ** (-width) - 25.0)
    hi = np.searchsorted(f, f * 2 ** width + 25.0, "right")
    e = (cs[hi] - cs[lo]) / np.maximum(hi - lo, 1)
    return 10 * np.log10(e + 1e-9)


def band_levels(x):
    f = freqs(len(x))
    e = envelope(x)
    return np.interp(BANDS, f, e) - rms_db(x)


def resample_loop(x, ratio):
    """Periodic resampling: the loop played `ratio` times faster, as a new (shorter) loop."""
    m = int(round(len(x) / ratio))
    s = np.fft.rfft(x)
    t = np.zeros(m // 2 + 1, complex)
    k = min(len(s), len(t))
    t[:k] = s[:k]
    t[-1] = t[-1].real
    return np.fft.irfft(t, m) * m / len(x)


def shift_rpm(x, ratio, keep=0.75):
    """Change the revs but keep the formants (pipes and body do not move with rpm)."""
    y = resample_loop(x, ratio)
    if abs(ratio - 1.0) < 0.02:
        return y
    f = freqs(len(y))
    env_x = envelope(x)
    fx = freqs(len(x))
    want = np.interp(f, fx, env_x)            # envelope of the original recording
    have = np.interp(f / ratio, fx, env_x)    # what plain resampling produced
    g = np.clip((want - have) * keep, -14, 12)
    g[f > 12000] *= 0.3
    return cfilt(y, db(g))


def extend(x, rpm, secs, seed):
    """A longer loop made of randomly chosen runs of whole engine cycles of x (less 'static')."""
    rng = np.random.default_rng(seed)
    n = len(x)
    nc_src = max(1, int(round(n / SR * rpm / 120.0)))
    cyc = n / nc_src
    nc = max(int(round(secs * rpm / 120.0)), nc_src)
    if nc == nc_src:
        return x.copy()
    m = int(round(nc * cyc))
    out = np.zeros(m)
    fadelen = int(min(cyc, 0.04 * SR))
    run = max(1, int(round(0.22 * SR / cyc)))        # about 220 ms per run
    cuts = list(range(0, nc, run))
    if nc - cuts[-1] < max(1, run // 2) and len(cuts) > 1:
        cuts.pop()
    cuts.append(nc)
    for i in range(len(cuts) - 1):
        a, b = int(round(cuts[i] * cyc)), int(round(cuts[i + 1] * cyc))
        src = int(round(rng.integers(0, nc_src) * cyc))
        ln = b - a + fadelen
        win = np.ones(ln)
        ramp = np.linspace(0, 1, fadelen + 2)[1:-1]
        win[:fadelen] = ramp
        win[-fadelen:] = 1 - ramp
        out[(a + np.arange(ln)) % m] += x[(src + np.arange(ln)) % n] * win
    return out


def periodic(x, rpm):
    """Cut the recording to a loop of its own: a whole number of engine cycles, the length tuned by
    waveform correlation, the tail cross-faded over the head. (The MP3s do not decode sample-exact,
    so they do not loop cleanly as they are.) Returns (loop, its exact rpm)."""
    cyc = 120.0 / rpm * SR
    margin = 64
    xf = int(min(max(2 * cyc, 0.04 * SR), 0.12 * len(x)))
    k = int((len(x) - 2 * margin - xf - 0.02 * cyc) / (cyc * 1.012))
    head = x[margin:margin + xf]
    best = (-2.0, 0)
    for ln in range(int(k * cyc * 0.99), int(k * cyc * 1.01)):
        if margin + ln + xf > len(x):
            break
        tail = x[margin + ln:margin + ln + xf]
        c = float(np.dot(head, tail) / (np.linalg.norm(head) * np.linalg.norm(tail) + 1e-12))
        if c > best[0]:
            best = (c, ln)
    corr, ln = best
    body = x[margin:margin + ln].copy()
    u = np.linspace(0, 1, xf)
    a, b = u, 1 - u                      # correlated material: gains add to one
    norm = np.sqrt(a * a + b * b + 2 * a * b * max(corr, 0.0))
    body[:xf] = (body[:xf] * a + x[margin + ln:margin + ln + xf] * b) / norm
    return body, k * 120.0 * SR / ln


def backfires():
    out = []
    for i in range(1, 5):
        x = load_rec(CT + "bf%d.mp3" % i)
        a = np.abs(x)
        start = max(0, int(np.argmax(a > a.max() * 0.2)) - int(0.004 * SR))
        x = x[start:]
        out.append(peak(fade(x, 0.001, 0.12), -2))
    return out


def overrun(on, rpm, cyl, seed, pops):
    """Off-load version of an on-load loop: darker, softer, uneven firing, a few pops.
    Same length and phase as the on loop, so the two can cross-fade without phasing."""
    rng = np.random.default_rng(seed)
    n = len(on)
    f = freqs(n)
    x = cfilt(on, h_lp(f, 600 + rpm * 0.22, 1) * h_peak(f, 140, 1.0, 3.0))
    per = n / max(1.0, n / SR * rpm / 120.0 * cyl / 2.0)    # every other firing
    k = max(4, int(round(n / per)))
    g = np.clip(rng.normal(1.0, 0.28, k), 0.35, 1.6)
    idx = np.arange(n) / n * k
    x = x * np.interp(idx, np.arange(k + 1), np.concatenate([g, g[:1]]))
    x = level(x, -20)
    if rpm > 1500:
        for _ in range(int(n / SR * 5)):
            p = pops[rng.integers(0, 4)][: int(0.07 * SR)].copy()
            p *= np.exp(-np.arange(len(p)) / SR * 55)
            i = (rng.integers(0, n) + np.arange(len(p))) % n
            x[i] += p * rng.uniform(0.05, 0.22)
    return x


def make_engine():
    for old in os.listdir(OUT):
        if old.startswith("eng_"):
            os.remove(os.path.join(OUT, old))
    src, true_rpm = {}, {}
    for k, v in RECS.items():
        src[k], true_rpm[k] = periodic(load_rec(v[0] + k + ".mp3"), v[2])
    pops = backfires()
    for sname, loops in SETS.items():
        lo, hi = RANGE[sname]
        for side, col in (("on", 1), ("off", 2)):
            if side == "off" and loops[0][2] is None:
                continue
            raw = []
            for i, spec in enumerate(loops):
                rpm, key = spec[0], spec[col]
                base = true_rpm[key]
                y = shift_rpm(src[key], rpm / base)
                secs = 2.6 if i == 0 else 1.7
                raw.append(extend(y, rpm, secs, 500 + i))
            # matching EQ: half way towards the average colour of the set
            levels = np.array([band_levels(x) for x in raw])
            target = levels.mean(axis=0)
            for i, x in enumerate(raw):
                rpm = loops[i][0]
                corr = np.clip((target - levels[i]) * 0.5, -7, 7)
                f = freqs(len(x))
                g = np.interp(np.log(np.maximum(f, 20)), np.log(BANDS), corr)
                x = cfilt(x, db(g) * h_hp(f, 28, 3) * h_lp(f, 15000, 3))
                u = np.clip((rpm - lo) / (hi - lo), 0, 1)
                x = level(x, -18.0 + 3.0 * u - (4.0 if side == "off" else 0.0), -3.0)
                save("eng_%s_%d_%s" % (sname, i, side), x, 6.0)
                if side == "on" and loops[0][2] is None:
                    cyl = RECS[loops[i][1]][1]
                    off = overrun(x, rpm, cyl, 900 + i, pops)
                    save("eng_%s_%d_off" % (sname, i), level(off, -18.0 + 3.0 * u - 4.5, -3.0), 6.0)
    # intake roar: air noise gulping at a reference firing rate (4000 rpm, played by rpm)
    n = int(2.0 * SR)
    rng = np.random.default_rng(91)
    f = freqs(n)
    air = cfilt(cnoise(n, rng, 180, 4200), h_peak(f, 420, 3, 10) * h_peak(f, 1100, 4, 7) * h_peak(f, 2300, 4, 4))
    t = np.arange(n) / n
    air *= 1 + 0.55 * np.sin(2 * np.pi * 266 * t) + 0.25 * np.sin(2 * np.pi * 133 * t + 1) + 0.15 * plfo(n, rng, 20)
    save("intake", level(air, -20))
    # turbo whistle (i6t): narrow tone with breath around it
    n = int(2.0 * SR)
    rng = np.random.default_rng(9)
    t = np.arange(n) / n
    ph = 6200 * t + 1.2 * plfo(n, rng, 16) + 0.12 * plfo(n, rng, 200)
    f = freqs(n)
    x = np.sin(2 * np.pi * ph) * (1 + 0.2 * plfo(n, rng, 30)) + 0.2 * np.sin(4 * np.pi * ph + 1)
    x = x * 0.5 + cfilt(cnoise(n, rng, 1500, 9000), h_peak(f, 3100, 9, 16)) * 0.3
    save("turbo", level(x, -20))
    for i, p in enumerate(pops):
        save("backfire_%d" % (i + 1), p)
    rng = np.random.default_rng(23)
    for v in range(1, 3):       # overrun crackle: a stutter of real pops
        x = np.zeros(int(1.1 * SR))
        at = 0.01
        while at < 0.75:
            p = pops[rng.integers(0, 4)][: int(0.11 * SR)]
            p = resample_loop(p, rng.uniform(0.9, 1.35))
            p = p * np.exp(-np.arange(len(p)) / SR * 30)
            i = int(at * SR)
            x[i:i + len(p)] += p[: len(x) - i] * rng.uniform(0.3, 1.0) * np.exp(-at * 1.6)
            at += rng.uniform(0.03, 0.14)
        save("crackle_%d" % v, peak(fade(x, 0.001, 0.15), -3))


# ================================================================ tyres and road
def seamless(x, xf):
    """Cross-fade the last xf samples over the head."""
    body = x[:-xf].copy()
    u = np.linspace(0, 1, xf)
    body[:xf] = body[:xf] * np.sin(u * np.pi / 2) + x[-xf:] * np.cos(u * np.pi / 2)
    return body


def make_tyre():
    raw = load_rec(MR + "tyre_squeal.mp3")[int(0.25 * SR):]
    sq = seamless(raw, int(0.5 * SR))
    f = freqs(len(sq))
    sq = cfilt(sq, h_hp(f, 180))
    save("skid", level(sq, -18), 5)
    # second voice: the same rubber lower and from another point of the take
    low = shift_rpm(np.roll(sq, len(sq) // 2), 0.8, 0.3)
    save("skid_low", level(low, -19), 5)
    rng = np.random.default_rng(5)
    n = len(sq)
    f = freqs(n)
    scrub = cfilt(sq, h_lp(f, 900, 2)) * 0.6
    scrub = scrub / np.std(scrub) * 0.5 + cnoise(n, rng, 160, 1300) * (1 + 0.35 * plfo(n, rng, 40))
    save("scrub", level(scrub, -20))
    n = int(3.0 * SR)
    f = freqs(n)
    rng = np.random.default_rng(12)
    road = cnoise(n, rng, 45, 420) * (1 + 0.2 * plfo(n, rng, 11)) + 0.45 * cnoise(n, rng, 500, 1800)
    road += 0.35 * cfilt(cnoise(n, rng, 60, 3000), h_peak(f, 190, 4, 12))
    save("road", level(road, -20))
    wet = cnoise(n, rng, 1200, 9000) * (1 + 0.25 * plfo(n, rng, 23)) + 0.45 * cnoise(n, rng, 300, 1400)
    drops = np.zeros(n)
    np.add.at(drops, rng.integers(0, n, 2600), rng.standard_normal(2600) * 6)
    wet += 0.35 * cfilt(drops, h_hp(f, 2000) * h_lp(f, 8000))
    save("wet", level(wet, -21))
    # kerb: two wheels thumping over painted teeth, 22 per second at unit pitch
    n = int(2.0 * SR)
    f = freqs(n)
    k = 44
    x = np.zeros(n)
    tt = np.arange(int(0.05 * SR)) / SR
    rng = np.random.default_rng(13)
    for i in range(k):
        for off, a in ((0.0, 1.0), (0.012, 0.6)):
            hit = np.sin(2 * np.pi * rng.uniform(68, 92) * tt) * np.exp(-tt * 75) * 2.0
            hit += rng.standard_normal(len(tt)) * np.exp(-tt * 190) * 0.5
            j = (int((i / k * 2.0 + off) * SR) + np.arange(len(tt))) % n
            x[j] += hit * a * rng.uniform(0.75, 1.1)
    x = cfilt(x, h_lp(f, 1500) * h_peak(f, 220, 2, 6))
    save("kerb", level(x, -17))
    # wind: broad, gusting, no hiss on top
    rng = np.random.default_rng(6)
    n = int(4.0 * SR)
    x = cnoise(n, rng, 45, 380) * (1 + 0.35 * plfo(n, rng, 13))
    x += 0.6 * cnoise(n, rng, 350, 1600) * (1 + 0.5 * plfo(n, rng, 23))
    x += 0.16 * cnoise(n, rng, 1600, 6500) * (1 + 0.4 * plfo(n, rng, 37))
    save("wind", level(x, -20))


# ================================================================ effects
def tl(dur):
    return np.arange(int(dur * SR)) / SR


def noise(t, rng, lo, hi, order=2):
    sos = butter(order, [lo, hi], "bandpass", fs=SR, output="sos")
    x = sosfilt(sos, rng.standard_normal(len(t)))
    return x / (np.std(x) + 1e-12)


def sweep(t, f0, f1, k):
    fr = f1 + (f0 - f1) * np.exp(-t * k)
    return np.sin(2 * np.pi * np.cumsum(fr) / SR)


def later(t, at):
    return np.maximum(t - at, 0), (t >= at).astype(float)


def room(x, secs, wet, seed, tone=4500):
    rng = np.random.default_rng(seed)
    ln = int(secs * SR)
    ir = rng.standard_normal(ln) * np.exp(-np.arange(ln) / SR * 6.9 / secs)
    ir[: int(0.006 * SR)] = 0
    b, a = butter(2, tone, "low", fs=SR)
    ir = lfilter(b, a, ir)
    ir /= np.sqrt(np.sum(ir ** 2))
    m = len(x) + ln
    y = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)[: len(x)]
    return x + y * wet


def metal(t, rng, count, lo, hi, decay, at=0.0):
    """A struck panel: many inharmonic damped modes, each slightly bending, plus a second buzz."""
    tt, on = later(t, at)
    x = np.zeros(len(t))
    for _ in range(count):
        f = np.exp(rng.uniform(np.log(lo), np.log(hi)))
        d = decay * rng.uniform(0.6, 2.2) * (1 + f / 2500)
        bend = 1 + rng.uniform(-0.02, 0.05) * np.exp(-tt * 25)
        rattle = 1 + rng.uniform(0, 0.8) * np.sin(2 * np.pi * rng.uniform(18, 70) * tt)
        x += np.sin(2 * np.pi * f * np.cumsum(bend * on) / SR + rng.random() * 6) * np.exp(-tt * d) * rattle \
            * rng.uniform(0.3, 1.0) * (lo / f) ** 0.25
    return x * on * np.minimum(tt / 0.0015, 1) / np.sqrt(count)


def crunch(t, rng, at, dur, lo, hi):
    """Crumpling: a dense, thinning rain of tiny noise bursts."""
    x = np.zeros(len(t))
    base = noise(t, rng, lo, hi)
    env = np.zeros(len(t))
    for _ in range(int(dur * 260)):
        s = at + rng.random() ** 1.7 * dur
        i = int(s * SR)
        ln = int(rng.uniform(0.002, 0.012) * SR)
        if i + ln < len(t):
            env[i:i + ln] += np.exp(-np.arange(ln) / (ln * 0.3)) * rng.random() ** 2 * (1 - (s - at) / dur)
    x = base * env
    return x


def glass(t, rng, at, dur, count):
    x = np.zeros(len(t))
    for _ in range(count):
        s = at + rng.random() ** 1.8 * dur
        i = int(s * SR)
        ln = int(0.09 * SR)
        if i + ln >= len(t):
            continue
        tt = np.arange(ln) / SR
        f = rng.uniform(2600, 9000)
        g = np.sin(2 * np.pi * f * tt) + 0.6 * np.sin(2 * np.pi * f * rng.uniform(1.31, 1.73) * tt)
        x[i:i + ln] += g * np.exp(-tt * rng.uniform(70, 240)) * rng.random() ** 2 * (1 - 0.7 * (s - at) / dur)
    return x


def thud(t, at, f0, f1, k, dec):
    tt, on = later(t, at)
    return sweep(tt, f0, f1, k) * np.exp(-tt * dec) * on * np.minimum(tt / 0.003, 1)


def fx_hit_small(v):
    t = tl(0.6)
    rng = np.random.default_rng(100 + v)
    x = 1.5 * thud(t, 0, 170 + 20 * v, 70, 30, 24)
    x += noise(t, rng, 150, 3500) * np.exp(-t * 55) * 0.8
    x += 1.6 * metal(t, rng, 26, 180 + 40 * v, 3800, 18)
    x += 0.5 * crunch(t, rng, 0.0, 0.14, 600, 6000)
    x += 0.25 * metal(t, rng, 10, 400, 2500, 26, 0.05 + 0.02 * v)
    return peak(fade(np.tanh(room(x, 0.35, 0.25, 7 + v) * 0.8), 0.0008, 0.1), -5)


def fx_hit_big(v):
    t = tl(1.5)
    rng = np.random.default_rng(110 + v)
    x = 2.2 * thud(t, 0, 130 + 15 * v, 38, 14, 8)
    x += noise(t, rng, 90, 6000) * np.exp(-t * 20)
    x += 2.2 * metal(t, rng, 48, 120 + 25 * v, 5200, 6.5)
    x += 1.4 * crunch(t, rng, 0.0, 0.42, 300, 7000)
    x += 0.55 * glass(t, rng, 0.02, 0.8, 90 + 30 * v)
    for i in range(3):          # parts hitting again
        at = 0.13 + 0.17 * i + rng.uniform(0, 0.09)
        x += (0.7 - 0.18 * i) * (thud(t, at, 150, 70, 25, 22) + metal(t, rng, 14, 250, 4000, 16, at))
    x += 0.3 * crunch(t, rng, 0.3, 0.9, 1500, 9000)
    return peak(fade(np.tanh(room(x, 0.7, 0.3, 17 + v) * 0.75), 0.0008, 0.2), -1.5)


def fx_wreck(v):
    t = tl(2.4)
    rng = np.random.default_rng(120 + v)
    x = 2.4 * thud(t, 0, 120, 30, 9, 4.5) + noise(t, rng, 80, 7000) * np.exp(-t * 9)
    x += 2.4 * metal(t, rng, 60, 90 + 20 * v, 5000, 4.5)
    x += 1.5 * crunch(t, rng, 0.0, 0.7, 250, 7000)
    x += 0.6 * glass(t, rng, 0.03, 1.4, 190)
    at = 0.2
    for i in range(5):          # tumbling
        at += rng.uniform(0.16, 0.32)
        a = 0.95 * 0.78 ** i
        x += a * (1.5 * thud(t, at, 130, 50, 20, 14) + 1.6 * metal(t, rng, 22, 140, 4200, 10, at)
                  + crunch(t, rng, at, 0.14, 400, 6000) + 0.3 * glass(t, rng, at, 0.2, 25))
    scr, on = later(t, 0.5)     # a panel dragging on the road
    x += 0.25 * noise(t, rng, 700, 4500) * np.exp(-scr * 2.6) * on * np.clip(1 + 0.7 * noise(t, rng, 8, 45), 0, 3)
    return peak(fade(np.tanh(room(x, 0.9, 0.3, 27 + v) * 0.7), 0.0008, 0.3), -1.5)


def fx_land(v):
    t = tl(0.7)
    rng = np.random.default_rng(27 + v)
    x = 2.0 * thud(t, 0, 105 + 10 * v, 40, 14, 11) + 1.3 * thud(t, 0.035 + 0.01 * v, 95, 42, 14, 14)
    x += noise(t, rng, 60, 900) * np.exp(-t * 22) * 0.9
    x += 0.7 * metal(t, rng, 16, 200, 2400, 20)
    x += 0.35 * crunch(t, rng, 0.02, 0.22, 1200, 7000)
    return peak(fade(np.tanh(room(x, 0.35, 0.2, 9) * 0.8), 0.002, 0.1), -3)


def fx_knock():
    t = tl(0.9)
    rng = np.random.default_rng(66)
    x = 2.0 * thud(t, 0, 210, 55, 16, 10) + noise(t, rng, 300, 6000) * np.exp(-t * 35)
    x += 1.6 * metal(t, rng, 30, 250, 4500, 9) + 0.8 * crunch(t, rng, 0, 0.25, 500, 6000)
    for at, m in ((0.09, 76), (0.19, 83)):
        x += bell(np.maximum(t - at, 0), m, 7.0) * (t >= at) * 0.5
    return peak(fade(np.tanh(x * 0.8), 0.001, 0.12), -2)


def fx_scrape(v):
    n = int(2.0 * SR)
    rng = np.random.default_rng(130 + v)
    f = freqs(n)
    imp = np.zeros(n)
    np.add.at(imp, rng.integers(0, n, 700), rng.standard_normal(700) * 12)
    x = imp + cnoise(n, rng, 500, 8000) * 0.7
    h = h_hp(f, 200)
    for _ in range(9):
        h = h * h_peak(f, np.exp(rng.uniform(np.log(350), np.log(5500))), rng.uniform(8, 20), rng.uniform(8, 15))
    x = cfilt(x, h)
    x /= np.std(x)
    x *= np.clip(1 + 0.6 * cnoise(n, rng, 5, 40), 0.1, 3)
    x = np.tanh(x * 0.8) + 0.3 * cnoise(n, rng, 60, 300)
    return level(x, -17)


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
    return fade(room(out, 0.6, 0.35, 3, 6000), 0.001, 0.2)


def beep(f, dur, hold):
    t = tl(dur)
    env = np.where(t < hold, 1.0, np.exp(-(t - hold) * 18))
    x = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(4 * np.pi * f * t) + 0.18 * np.sin(6 * np.pi * f * t)
    x += 0.4 * np.sin(2 * np.pi * f * 1.004 * t)
    return fade(x * env, 0.004, 0.03)


def swept_noise(t, rng, f0, f1, secs):
    u = np.clip(t / secs, 0, 1)
    cents = f0 * (f1 / f0) ** (np.arange(5) / 4.0)
    x = np.zeros(len(t))
    for k, c in enumerate(cents):
        x += noise(t, rng, c * 0.7, min(c * 1.4, 18000)) * np.clip(1 - np.abs(u * 4 - k), 0, 1)
    return x


def fx_click():
    t = tl(0.07)
    rng = np.random.default_rng(20)
    x = np.sin(2 * np.pi * 1900 * t) * np.exp(-t * 90) + 0.5 * np.sin(2 * np.pi * 950 * t) * np.exp(-t * 60)
    x += 0.15 * noise(t, rng, 3000, 9000) * np.exp(-t * 400)
    return peak(fade(x, 0.001, 0.01), -8)


def fx_shift():
    """Gearbox: lever clack, dog engagement, driveline thump."""
    t = tl(0.3)
    rng = np.random.default_rng(21)
    x = noise(t, rng, 1200, 6500) * np.exp(-t * 160) * 0.7
    x += 1.2 * metal(t, rng, 12, 500, 4200, 55)
    tt, on = later(t, 0.055)
    x += on * noise(t, rng, 500, 3000) * np.exp(-tt * 120) * 0.8
    x += 0.8 * metal(t, rng, 8, 300, 2200, 45, 0.055)
    x += 1.6 * thud(t, 0.055, 130, 55, 35, 30)
    return peak(fade(np.tanh(x * 0.8), 0.0008, 0.05), -4)


def fx_blowoff(v):
    t = tl(0.75)
    rng = np.random.default_rng(22 + v)
    hiss = noise(t, rng, 2200, 10000) * 0.6 + noise(t, rng, 800, 3200) * 0.6
    rate = (30 + 8 * v) * np.exp(-t * 2.2) + 7
    ph = np.cumsum(rate) / SR
    flut = 0.3 + 0.7 * np.exp(-((ph % 1.0) * 3.2))        # "stu-tu-tu" compressor surge
    x = hiss * np.where(v == 0, flut, 0.55 + 0.45 * flut) * np.exp(-t * (5.5 + v)) * np.minimum(t / 0.01, 1)
    x += 0.25 * sweep(t, 3200, 1100, 5) * np.exp(-t * 9) * np.minimum(t / 0.02, 1)
    return peak(fade(x, 0.002, 0.1), -6)


def fx_nitro_start():
    t = tl(1.2)
    rng = np.random.default_rng(24)
    boom = sweep(t, 150, 34, 7) * np.exp(-t * 3.6) * np.minimum(t / 0.004, 1)
    crack = noise(t, rng, 500, 7000) * np.exp(-t * 45) * 0.45
    m = np.clip(t / 0.45, 0, 1)
    whoosh = (noise(t, rng, 200, 900) * (1 - m) + noise(t, rng, 900, 6000) * m) * np.minimum(t / 0.18, 1) \
        * np.exp(-np.maximum(t - 0.3, 0) * 4.5) * 0.3
    return peak(fade(np.tanh(1.6 * (boom + crack * 0.6)) + whoosh, 0.001, 0.15), -1.5)


def loop_nitro():
    n = int(2.0 * SR)
    rng = np.random.default_rng(7)
    f = freqs(n)
    roar = cfilt(cnoise(n, rng, 100, 5500), h_peak(f, 240, 2, 9) * h_peak(f, 850, 2.5, 7) * h_peak(f, 3100, 3, 6))
    roar /= np.std(roar)
    x = roar * (1 + 0.35 * cnoise(n, rng, 12, 45)) + 0.7 * cnoise(n, rng, 40, 120)
    t = np.arange(n) / n
    x += 0.1 * np.sin(2 * np.pi * 8600 * t + 3 * plfo(n, rng, 20))
    return level(np.tanh(x * 0.8), -16)


def fx_nitro_perfect():
    t = tl(0.8)
    rng = np.random.default_rng(60)
    ding = bell(t, 88, 7.0) * 0.5 + bell(np.maximum(t - 0.07, 0), 95, 6.0) * 0.45 * (t >= 0.07)
    rush = swept_noise(t, rng, 500, 6000, 0.35) * np.minimum(t / 0.08, 1) * np.exp(-np.maximum(t - 0.2, 0) * 6) * 0.28
    return peak(fade(np.tanh(ding + rush + sweep(t, 170, 60, 14) * np.exp(-t * 9) * 0.7), 0.002, 0.12), -3)


def fx_nitro_storm():
    t = tl(1.5)
    rng = np.random.default_rng(61)
    boom = sweep(t, 190, 28, 6) * np.exp(-t * 2.6) * np.minimum(t / 0.004, 1) * 1.5
    crack = noise(t, rng, 300, 9000) * np.exp(-t * 30) * 0.7
    jet = swept_noise(t, rng, 250, 7000, 0.7) * np.minimum(t / 0.1, 1) * np.exp(-np.maximum(t - 0.55, 0) * 3.5) * 0.35
    ph = np.cumsum(220 * 2 ** (np.clip(t / 0.6, 0, 1) * 2.4)) / SR
    whine = (np.sin(2 * np.pi * ph) + 0.5 * np.sin(2 * np.pi * ph * 1.505)) * np.minimum(t / 0.15, 1) \
        * np.exp(-np.maximum(t - 0.5, 0) * 4) * 0.3
    zap = sum(bell(t, m, 3.5) for m in (76, 83, 88)) * 0.13
    return peak(fade(np.tanh(1.3 * (boom + crack)) + jet + whine + zap, 0.001, 0.2), -1.5)


def fx_nitro_miss():
    t = tl(0.4)
    rng = np.random.default_rng(62)
    x = np.zeros(len(t))
    for at, f in ((0.0, 196.0), (0.13, 147.0)):
        tt, on = later(t, at)
        x += np.sign(np.sin(2 * np.pi * f * tt)) * np.exp(-tt * 18) * on * np.minimum(tt / 0.003, 1) * 0.5
    x = lp(x, 1500) + noise(t, rng, 2000, 6000) * np.exp(-t * 14) * 0.08
    return peak(fade(x, 0.002, 0.05), -7)


def fx_bottle():
    t = tl(0.55)
    rng = np.random.default_rng(63)
    x = np.zeros(len(t))
    for i, m in enumerate((81, 85, 88, 93)):
        tt, on = later(t, i * 0.045)
        x += bell(tt, m, 11.0) * on * 0.4
    x += noise(t, rng, 3000, 11000) * np.exp(-t * 9) * 0.12 * np.minimum(t / 0.02, 1)
    return peak(fade(x, 0.002, 0.08), -5)


def fx_trick():
    t = tl(1.0)
    rng = np.random.default_rng(64)
    x = swept_noise(t, rng, 3500, 300, 0.4) * np.sin(np.pi * np.clip(t / 0.4, 0, 1)) * 0.35
    for i, m in enumerate((72, 76, 79, 84)):
        tt, on = later(t, 0.18 + i * 0.06)
        x += bell(tt, m, 6.0) * on * 0.3
    return peak(fade(x, 0.005, 0.15), -4)


def fx_chat():
    t = tl(0.2)
    x = np.sin(2 * np.pi * np.cumsum(520 + 700 * np.clip(t / 0.06, 0, 1)) / SR) * np.exp(-t * 28) * np.minimum(t / 0.004, 1)
    return peak(fade(x, 0.002, 0.03), -9)


def siren(kind):
    """Own two patterns: a: slow wail, b: fast two-step yelp. Loops."""
    dur = 4.0 if kind == "a" else 2.4
    n = int(dur * SR)
    t = np.arange(n) / n
    if kind == "a":
        fr = 640 + 620 * (0.5 - 0.5 * np.cos(2 * np.pi * 2 * t)) ** 0.8
    else:
        u = (t * 8) % 1.0
        fr = 720 + 680 * np.clip(np.sin(np.pi * u), 0, 1) ** 0.6
    ph = np.cumsum(fr) / SR
    ph *= np.round(ph[-1]) / ph[-1]
    x = np.tanh(3.5 * np.sin(2 * np.pi * ph)) + 0.3 * np.sin(4 * np.pi * ph + 1)
    f = freqs(n)
    x = cfilt(x, h_hp(f, 450) * h_lp(f, 4200) * h_peak(f, 1100, 2, 7) * h_peak(f, 2600, 3, 5))  # horn speaker
    return level(x, -18)


def fx_horn():
    t = tl(0.9)
    x = np.zeros(len(t))
    for f in (392.0, 493.9):
        for det in (0.997, 1.004):
            x += saw(f * det, len(t)) + 0.4 * square(f * det * 0.5, len(t))
    x = lp(hp(x, 250), 3400)
    x = np.tanh(x * 0.9) * np.minimum(t / 0.025, 1) * np.minimum((0.9 - t) / 0.09, 1)
    return peak(x, -5)


def fx_emp():
    t = tl(1.1)
    rng = np.random.default_rng(70)
    x = sweep(t, 2400, 60, 6) * np.exp(-t * 3.5) + thud(t, 0, 130, 35, 8, 4)
    x += noise(t, rng, 1500, 9000) * np.exp(-t * 4) * (noise(t, rng, 30, 90) > 0.8) * 0.5
    x += np.sin(2 * np.pi * 100 * t + 6 * np.sin(2 * np.pi * 47 * t)) * np.exp(-t * 3) * 0.6
    return peak(fade(np.tanh(x), 0.001, 0.15), -3)


def fx_shield():
    t = tl(1.2)
    rng = np.random.default_rng(71)
    x = np.zeros(len(t))
    for m in (64, 71, 76, 83):
        x += saw(note_hz(m + 0.07), len(t), rng.random()) + saw(note_hz(m - 0.07), len(t), rng.random())
    x = lp(x, 3000) * np.minimum(t / 0.2, 1) * np.exp(-np.maximum(t - 0.4, 0) * 3.5) * 0.15
    x += swept_noise(t, rng, 300, 5000, 0.5) * np.minimum(t / 0.1, 1) * np.exp(-t * 3.5) * 0.25
    x += bell(t, 88, 3.0) * 0.3
    return peak(fade(x, 0.002, 0.2), -4)


def fx_spike():
    t = tl(0.9)
    rng = np.random.default_rng(72)
    x = np.zeros(len(t))
    for i in range(9):          # the strip unfolding
        x += 0.8 * metal(t, rng, 6, 1200, 6000, 60, i * 0.045 + rng.uniform(0, 0.01))
    x += noise(t, rng, 1800, 9000) * np.exp(-np.maximum(t - 0.42, 0) * 9) * (t > 0.42) * 0.45    # tyres deflating
    x += 1.2 * thud(t, 0.42, 120, 60, 20, 18)
    return peak(fade(np.tanh(x), 0.001, 0.15), -4)


def fx_cash():
    t = tl(0.8)
    rng = np.random.default_rng(73)
    x = bell(t, 93, 9) * 0.5
    tt, on = later(t, 0.09)
    x += bell(tt, 100, 6) * on * 0.6
    for i in range(10):
        x += 0.18 * metal(t, rng, 4, 4000, 9000, 70, 0.05 + i * 0.028)
    return peak(fade(x, 0.001, 0.15), -5)


def fx_radio(v):
    t = tl(0.55)
    rng = np.random.default_rng(74 + v)
    x = noise(t, rng, 500, 3000) * 0.12 * (np.exp(-t * 18) + np.exp(-np.maximum(t - 0.4, 0) * 30) * (t > 0.4))
    tones = [(0.04, 1180), (0.13, 1560)] if v == 0 else [(0.04, 1400), (0.11, 1400), (0.18, 1050)]
    for at, f in tones:
        g = ((t >= at) & (t < at + 0.06)).astype(float)
        x += lp(g, 400) * np.sin(2 * np.pi * f * t) * 0.6
    x += noise(t, rng, 600, 2800) * 0.02
    return peak(fade(np.tanh(x * 1.5), 0.002, 0.03), -8)


def loop_heli():
    n = int(4.0 * SR)
    rng = np.random.default_rng(75)
    f = freqs(n)
    t = np.arange(n) / n
    beat = 44          # blade passes per loop (11 per second)
    u = (t * beat) % 1.0
    chop = np.exp(-u * 5.0) * np.minimum(u / 0.06, 1)
    x = cnoise(n, rng, 40, 600) * (0.15 + chop * 1.6) + 0.8 * np.sin(2 * np.pi * 88 * t) * chop
    x += 0.07 * np.sin(2 * np.pi * 1680 * t) + 0.1 * cnoise(n, rng, 900, 2500)
    x = cfilt(x, h_lp(f, 900, 1)) * (1 + 0.25 * plfo(n, rng, 5))
    return level(x, -22)


def fx_thunder(v):
    t = tl(5.5)
    rng = np.random.default_rng(76 + v)
    x = noise(t, rng, 600, 7000) * np.exp(-t * 9) * (0.5 if v == 0 else 0.15)
    env = np.zeros(len(t))
    for _ in range(14):
        tt, on = later(t, rng.random() ** 1.3 * 2.6 + 0.02)
        env += on * np.minimum(tt / 0.08, 1) * np.exp(-tt * rng.uniform(1.2, 4)) * rng.random()
    x += noise(t, rng, 25, 190) * env * 1.6 + noise(t, rng, 190, 900) * env ** 2 * 0.12
    return peak(fade(np.tanh(x * 0.6), 0.001, 1.2), -3)


def loop_rain():
    n = int(4.0 * SR)
    rng = np.random.default_rng(67)
    f = freqs(n)
    x = 0.5 * cnoise(n, rng, 900, 7000) * (1 + 0.12 * plfo(n, rng, 7)) + 0.4 * cnoise(n, rng, 150, 900)
    drops = np.zeros(n)
    ln = int(0.012 * SR)
    tt = np.arange(ln) / SR
    for _ in range(1700):
        i = rng.integers(0, n)
        drops[(i + np.arange(ln)) % n] += np.sin(2 * np.pi * rng.uniform(1500, 6500) * tt) * np.exp(-tt * 500) * rng.random() ** 3
    return level(cfilt(x + drops * 1.8, h_lp(f, 9000) * h_hp(f, 120)), -21)


def loop_storm():
    """Sand storm: howling wind with whistling gusts and grit."""
    n = int(8.0 * SR)
    rng = np.random.default_rng(68)
    f = freqs(n)
    g = 0.5 + 0.5 * plfo(n, rng, 6)
    x = cnoise(n, rng, 50, 420) * (0.6 + 0.8 * g)
    for fc, a in ((480, 0.5), (760, 0.35), (1250, 0.2)):
        band = cfilt(cnoise(n, rng, fc * 0.6, fc * 1.6), h_peak(f, fc, 14, 18))
        x += a * band / np.std(band) * np.clip(plfo(n, rng, 9), 0, 1) ** 1.5 * 1.6
    x += 0.2 * cnoise(n, rng, 2500, 9000) * g ** 2
    return level(x, -20)


def loop_city():
    n = int(10.0 * SR)
    rng = np.random.default_rng(69)
    f = freqs(n)
    t = np.arange(n) / SR
    x = cnoise(n, rng, 40, 500) * (1 + 0.3 * plfo(n, rng, 8)) + 0.22 * cnoise(n, rng, 500, 2500)
    for _ in range(5):          # cars passing far away
        c, w = rng.uniform(0, 10), rng.uniform(0.6, 1.4)
        d = (t - c + 5) % 10 - 5
        x += 0.9 * cnoise(n, rng, 120, 1100) * np.exp(-(d / w) ** 2)
    for _ in range(3):          # distant horns
        c = rng.uniform(0, 9)
        g = ((t > c) & (t < c + 0.35)).astype(float)
        x += cfilt(g, h_lp(f, 12)) * (np.sin(2 * np.pi * 415 * t) + np.sin(2 * np.pi * 523 * t)) * 0.12
    return level(cfilt(x, h_lp(f, 3500)), -24)


def loop_sea():
    n = int(12.0 * SR)
    rng = np.random.default_rng(81)
    t = np.arange(n) / n
    x = 0.35 * cnoise(n, rng, 60, 600)
    for cyc, ph in ((2, 0.0), (3, 0.4)):
        s = (0.5 - 0.5 * np.cos(2 * np.pi * (cyc * t + ph))) ** 2.5
        x += cnoise(n, rng, 200, 1800) * s * 0.8 + cnoise(n, rng, 1500, 7000) * np.roll(s, int(0.5 * SR)) ** 2 * 0.45
    return level(x, -23)


def make_fx():
    loops = {"nitro": loop_nitro(), "scrape_1": fx_scrape(0), "scrape_2": fx_scrape(1), "rain": loop_rain(),
             "storm": loop_storm(), "city": loop_city(), "sea": loop_sea(), "siren_a": siren("a"),
             "siren_b": siren("b"), "heli_far": loop_heli()}
    for k, v in loops.items():
        save(k, v)
    save("wind_storm", loop_storm())
    shots = {
        "click": fx_click(), "count": peak(beep(660, 0.36, 0.14), -6), "go": peak(beep(1320, 0.8, 0.4), -4),
        "shift": fx_shift(), "blowoff_1": fx_blowoff(0), "blowoff_2": fx_blowoff(1), "nitro_start": fx_nitro_start(),
        "knock": fx_knock(), "nitro_perfect": fx_nitro_perfect(), "nitro_storm": fx_nitro_storm(),
        "nitro_miss": fx_nitro_miss(), "bottle": fx_bottle(), "trick": fx_trick(), "chat": fx_chat(),
        "horn": fx_horn(), "emp": fx_emp(), "shield": fx_shield(), "spike": fx_spike(), "cash": fx_cash(),
        "radio_1": fx_radio(0), "radio_2": fx_radio(1), "thunder_1": fx_thunder(0), "thunder_2": fx_thunder(1),
        "land_1": fx_land(0), "land_2": fx_land(1),
        "win": peak(jingle(2.4, [(0.0, 64, 0.35, 0.8), (0.13, 68, 0.35, 0.8), (0.26, 71, 0.35, 0.8), (0.39, 76, 0.5, 0.9)]
                                + [(0.62, m, 1.5, 0.55) for m in (64, 68, 71, 76, 80)] + [(0.62, 40, 1.4, 0.9)], 0.45), -3),
        "lose": peak(jingle(2.0, [(0.0, 71, 0.45, 0.8), (0.22, 67, 0.45, 0.8), (0.44, 64, 0.5, 0.8)]
                                 + [(0.72, m, 1.2, 0.55) for m in (48, 55, 60, 63)], 0.2), -5),
        "lap": peak(jingle(0.85, [(0.0, 83, 0.35, 0.8), (0.09, 88, 0.6, 1.0)], 0.0), -5),
        "eliminated": peak(jingle(1.4, [(0.0, 64, 0.35, 0.8), (0.2, 63, 0.35, 0.8), (0.4, 58, 0.8, 0.9), (0.4, 46, 0.9, 0.8)], 0.55), -4),
        "join": peak(jingle(0.55, [(0.0, 74, 0.25, 0.8), (0.1, 81, 0.4, 0.9)], 0.0), -8),
        "unlock": peak(jingle(1.7, [(i * 0.09, m, 0.5, 0.7) for i, m in enumerate((67, 71, 74, 79, 83))]
                                   + [(0.5, m, 1.1, 0.5) for m in (55, 79, 86)], 0.25), -4),
        "star": peak(jingle(0.9, [(0.0, 88, 0.3, 0.7), (0.05, 95, 0.7, 0.9), (0.11, 100, 0.6, 0.4)], 0.0), -6),
    }
    for i in range(3):
        shots["hit_small_%d" % (i + 1)] = fx_hit_small(i)
        shots["hit_big_%d" % (i + 1)] = fx_hit_big(i)
        shots["wreck_%d" % (i + 1)] = fx_wreck(i)
    for k, v in shots.items():
        v = v - np.mean(v)
        if np.max(np.abs(v)) > db(-3.0):
            v = peak(v, -3.0)         # head room: Vorbis overshoots transients
        save(k, fade(v, 0.0005, 0.004))


# ================================================================ music
def note_hz(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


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


def env(n, a, d, s, r):
    t = np.arange(n) / SR
    e = np.where(t < a, t / a, s + (1 - s) * np.exp(-np.maximum(t - a, 0) / d))
    k = min(n, max(1, int(r * SR)))
    e[-k:] *= np.linspace(1, 0, k)
    return e


class Song:
    def __init__(self, bpm, bars, seed, swing=0.0):
        self.step = 60.0 / bpm / 4.0 * SR
        self.n = int(round(self.step * 16 * bars))
        self.bars = bars
        self.swing = swing
        self.rng = np.random.default_rng(seed)
        self.bus = {}

    def add(self, bus, step, x, gain=1.0, pan=0.0, loose=0.0):
        """Mix at a sixteenth position (tails wrap, so the song loops). loose = humanising in seconds."""
        b = self.bus.setdefault(bus, np.zeros((self.n, 2), np.float32))
        at = step * self.step + (self.swing * self.step if int(step) % 2 == 1 else 0.0)
        if loose:
            at += self.rng.normal(0, loose) * SR
            gain *= 1.0 + self.rng.normal(0, 0.09)
        i = (int(round(at)) + np.arange(len(x))) % self.n
        b[i, 0] += x * gain * min(1.0, 1.0 - pan)
        b[i, 1] += x * gain * min(1.0, 1.0 + pan)

    def dur(self, steps):
        return int(steps * self.step)

    def get(self, name):
        return self.bus.get(name, np.zeros((self.n, 2))).astype(float)


def kick(punch=1.0, tail=8.5):
    t = tl(0.42)
    rng = np.random.default_rng(40)
    x = sweep(t, 175, 45, 32) * np.exp(-t * tail)
    x += 0.3 * noise(t, rng, 1500, 8000) * np.exp(-t * 280)
    return fade(np.tanh(x * (1.4 + punch)), 0.0008, 0.06)


def snare(seed=41, tone=185, length=0.3, dec=19):
    t = tl(length)
    rng = np.random.default_rng(seed)
    x = noise(t, rng, 1100, 9500) * np.exp(-t * dec) * 0.65
    x += sweep(t, tone * 1.45, tone, 40) * np.exp(-t * 22)
    for d in (0.0, 0.009, 0.019):
        tt, on = later(t, d)
        x += 0.3 * noise(t, rng, 900, 3500) * np.exp(-tt * 80) * on
    return fade(np.tanh(x * 1.2), 0.0008, 0.04)


def rim():
    t = tl(0.09)
    x = np.sin(2 * np.pi * 1700 * t) * np.exp(-t * 130) + np.sin(2 * np.pi * 480 * t) * np.exp(-t * 90) * 0.6
    return fade(x, 0.0005, 0.01)


def hat(open_=False, seed=42):
    t = tl(0.28 if open_ else 0.07)
    rng = np.random.default_rng(seed)
    metal_ = sum(np.sign(np.sin(2 * np.pi * f * t)) for f in (3140, 4470, 5210, 6830, 8090, 9310))
    x = hp(noise(t, rng, 6500, 15000) * 0.8 + metal_ * 0.16, 6500, 4)
    return fade(x * np.exp(-t * (11 if open_ else 75)) * 0.35, 0.0008, 0.01)


def shaker(seed=47):
    t = tl(0.09)
    rng = np.random.default_rng(seed)
    return fade(noise(t, rng, 4000, 11000) * np.minimum(t / 0.02, 1) * np.exp(-t * 55) * 0.3, 0.001, 0.01)


def crash(seed=43):
    t = tl(2.4)
    rng = np.random.default_rng(seed)
    x = noise(t, rng, 3000, 14000) * np.exp(-t * 2.0) * 0.35 + sweep(t, 90, 30, 4) * np.exp(-t * 3)
    return fade(x, 0.001, 0.4)


def tom(m):
    t = tl(0.35)
    f = note_hz(m)
    rng = np.random.default_rng(int(m))
    x = sweep(t, f * 1.6, f, 30) * np.exp(-t * 10) + 0.2 * noise(t, rng, 200, 2500) * np.exp(-t * 40)
    return fade(x, 0.001, 0.05)


def riser(n, seed=44):
    rng = np.random.default_rng(seed)
    u = np.arange(n) / n
    w = rng.standard_normal(n)
    x = np.zeros(n)
    for k, (a, b) in enumerate([(300, 900), (900, 2500), (2500, 6000), (6000, 12000)]):
        sos = butter(2, [a, b], "bandpass", fs=SR, output="sos")
        x += sosfilt(sos, w) * np.clip(1 - np.abs(u * 3.6 - k), 0, 1)
    ph = np.cumsum(180 * 2 ** (u * 3)) / SR
    return fade(x * u ** 2 + 0.15 * np.sin(2 * np.pi * ph) * u ** 3, 0.01, 0.02)


def supersaw(m, n, rng, detune=0.16, voices=5):
    """Detuned saw stack as (left, right)."""
    out = [np.zeros(n), np.zeros(n)]
    for j, d in enumerate(np.linspace(-detune, detune, voices)):
        s = saw(note_hz(m + d + rng.normal(0, 0.01)), n, rng.random())
        pan = (j / (voices - 1)) * 2 - 1
        out[0] += s * (1 - 0.6 * max(pan, 0))
        out[1] += s * (1 + 0.6 * min(pan, 0))
    return out[0] / voices, out[1] / voices


def pad(song, bus, at, chord, steps, cutoff, gain, attack=0.35, release=0.5):
    n = song.dur(steps) + int(release * SR)
    l, r = np.zeros(n), np.zeros(n)
    for m in chord:
        a, b = supersaw(m, n, song.rng, 0.13, 4)
        l += a
        r += b
    e = env(n, min(attack, n / SR * 0.4), 10.0, 1.0, release)
    wob = 1 + 0.12 * np.sin(2 * np.pi * 0.23 * np.arange(n) / SR)
    for c, x in enumerate((l, r)):
        y = hp(lp(x, cutoff), 170) * e * wob / np.sqrt(len(chord))
        song.add(bus, at, y, gain, -0.85 if c == 0 else 0.85)


def sub_bass(m, n):
    t = np.arange(n) / SR
    f = note_hz(m)
    x = np.sin(2 * np.pi * f * t) + 0.18 * np.sin(4 * np.pi * f * t)
    return np.tanh(x * 1.5) * env(n, 0.006, 0.4, 0.8, 0.03)


def synth_bass(m, n, bright, rng):
    f = note_hz(m)
    raw = saw(f, n, rng.random()) + saw(f * 1.007, n, rng.random()) + 0.5 * square(f * 0.997, n)
    e = env(n, 0.003, 0.09, 0.0, 0.01)
    x = lp(raw, 220) * (1 - e) + lp(raw, 300 + 2200 * bright) * e
    return np.tanh(x * 1.1) * env(n, 0.004, 0.25, 0.7, 0.025)


def reese(m, n, open_, rng):
    """Growling bass: two wide saws beating, mid band only (the sub is separate)."""
    f = note_hz(m)
    x = saw(f * 2 ** (-0.22 / 12), n, rng.random()) + saw(f * 2 ** (0.22 / 12), n, rng.random())
    x = np.tanh(lp(x, 250 + 1600 * open_) * 2.2)
    return hp(x, 90) * env(n, 0.01, 0.4, 0.8, 0.04)


def pluck(m, n, cutoff, rng):
    f = note_hz(m)
    x = square(f, n, 0.28, rng.random()) + 0.6 * saw(f * 1.005, n, rng.random())
    e = env(n, 0.002, 0.05, 0.0, 0.01)
    x = lp(x, cutoff * 0.3) * (1 - e) + lp(x, cutoff) * e
    return x * env(n, 0.002, 0.13, 0.08, 0.02)


def keys(m, n):
    """Soft FM electric piano."""
    t = np.arange(n) / SR
    f = note_hz(m)
    x = np.sin(2 * np.pi * f * t + 1.6 * np.exp(-t * 3.5) * np.sin(2 * np.pi * f * t))
    x += 0.5 * np.sin(2 * np.pi * f * 1.003 * t + 0.8 * np.exp(-t * 9) * np.sin(2 * np.pi * f * 7 * t)) * np.exp(-t * 4)
    return x * env(n, 0.006, 0.9, 0.0, 0.08)


def lead(m, n, rng, cutoff=4200):
    t = np.arange(n) / SR
    f = note_hz(m)
    vib = 1 + 0.006 * np.sin(2 * np.pi * 5.4 * t) * np.clip((t - 0.18) * 5, 0, 1)
    glide = 2 ** (-0.5 / 12 * np.exp(-t * 45))
    x = np.zeros(n)
    for det, a in ((-0.11, 0.7), (0.0, 1.0), (0.12, 0.7)):
        d = note_hz(m + det) * vib * glide / SR
        p = (rng.random() + np.cumsum(d)) % 1.0
        x += a * (2 * p - 1 - blep(p, f / SR))
    return lp(x, cutoff) * env(n, 0.01, 0.3, 0.6, 0.06)


def motif(rng, chords, scale, root, bars_per_chord, density, low=67, high=86):
    """An original phrase over the chord loop: chord tones on beats, scale steps between.
    Returns [(step, midi, length)]; the rhythm cell repeats with a varied answer."""
    notes_in = [m for m in range(low, high + 1) if (m - root) % 12 in scale]
    cells = []
    for _ in range(2):
        pos, cell = 0, []
        while pos < 16:
            ln = int(rng.choice([2, 3, 4, 6], p=density))
            ln = min(ln, 16 - pos)
            if rng.random() > 0.16:
                cell.append((pos, ln))
            pos += ln
        cells.append(cell)
    cur = notes_in[len(notes_in) // 2]
    out = []
    total = len(chords) * bars_per_chord
    for bar in range(total):
        ch = chords[bar // bars_per_chord]
        cell = cells[bar % 2]
        for i, (pos, ln) in enumerate(cell):
            if pos % 8 == 0:
                tones = [m for m in notes_in if m % 12 in [c % 12 for c in ch]]
                cur = min(tones, key=lambda m: abs(m - cur) + rng.random() * 4)
            else:
                j = min(range(len(notes_in)), key=lambda k: abs(notes_in[k] - cur))
                j = int(np.clip(j + rng.choice([-2, -1, 1, 2], p=[0.15, 0.35, 0.35, 0.15]), 0, len(notes_in) - 1))
                cur = notes_in[j]
            out.append((bar * 16 + pos, cur, ln))
    return out


def echo(x, delay, fb, taps, tone):
    y = np.zeros_like(x)
    src = x.copy()
    for k in range(1, taps + 1):
        src = src[:, ::-1]
        y += np.roll(src, int(delay * k), axis=0) * fb ** k
    h = h_lp(freqs(len(x)), tone) * h_hp(freqs(len(x)), 300)
    for c in range(2):
        y[:, c] = cfilt(y[:, c], h)
    return y


def reverb(x, secs, seed, pre=0.018):
    rng = np.random.default_rng(seed)
    n = len(x)
    ln = int(secs * SR)
    y = np.zeros_like(x)
    for c in range(2):
        ir = np.zeros(n)
        ir[:ln] = rng.standard_normal(ln) * np.exp(-np.arange(ln) / SR * 6.9 / secs)
        ir[: int(pre * SR)] = 0
        ir = lp(hp(ir, 300), 6000)
        ir /= np.sqrt(np.sum(ir ** 2))
        y[:, c] = np.fft.irfft(np.fft.rfft(x[:, c]) * np.fft.rfft(ir), n)
    return y


def compress(x, thresh_db, ratio, attack, release, makeup_db=0.0):
    """Feed-forward compressor (block envelope, circular)."""
    hop = 64
    n = len(x)
    k = n // hop + 1
    mono = np.abs(x).max(axis=1)
    blocks = np.array([mono[i * hop:(i + 1) * hop].max(initial=0.0) for i in range(k)])
    a_c, r_c = np.exp(-hop / SR / attack), np.exp(-hop / SR / release)
    e = 0.0
    out = np.zeros(k)
    for _ in range(2):          # second pass carries the loop end into the start
        for i, v in enumerate(blocks):
            c = a_c if v > e else r_c
            e = c * e + (1 - c) * v
            out[i] = e
    over = np.maximum(20 * np.log10(out + 1e-9) - thresh_db, 0)
    gain = db(-over * (1 - 1 / ratio) + makeup_db)
    return x * np.interp(np.arange(n), np.arange(k) * hop, gain)[:, None]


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


def mix_down(s, kicks, depth, rev_secs, rms, peak_db=-1.5, rev=0.28):
    """Buses -> master: drum compression, side-chain, delays, reverb, glue, saturation."""
    drums = s.get("drum")
    drums /= np.max(np.abs(drums)) + 1e-9
    drums = compress(drums, -14, 3.5, 0.008, 0.09, 4.0)
    drums = np.tanh(drums * 1.3) / 1.3
    duck = pump(s, kicks, depth)
    bass = s.get("bass") * 0.42 * duck
    sub = s.get("sub") * 0.4 * duck
    lead_ = s.get("lead")
    lead_ = lead_ + echo(lead_, s.step * 3, 0.4, 4, 3800)
    arp = s.get("arp")
    arp = arp + echo(arp, s.step * 3, 0.34, 3, 3200)
    pads = s.get("pad")
    send = lead_ * 0.55 + pads * 0.6 + arp * 0.4 + s.get("snare") * 0.7 + drums * 0.04
    wet = reverb(send, rev_secs, 70) * rev * (0.45 + 0.55 * duck)
    mix = (drums * 0.8 + s.get("snare") * 0.7 + bass + sub + (arp + pads) * duck
           + lead_ * (0.5 + 0.5 * duck) + s.get("fx") * 0.8 + wet)
    f = freqs(s.n)
    h = h_hp(f, 30, 4) * h_lp(f, 16000, 4) * h_peak(f, 3200, 0.8, 1.5).real
    mix = np.stack([cfilt(mix[:, c], h) for c in range(2)], 1)
    mix /= np.sqrt(np.mean(mix ** 2))
    mix = compress(mix * db(rms), rms + 5, 2.0, 0.02, 0.18, 1.0)
    mix = np.tanh(mix * 1.25) / 1.25
    mix -= mix.mean(axis=0)
    mix *= db(rms - rms_db(mix))
    return np.tanh(mix / db(peak_db)) * db(peak_db)


MINOR = [0, 2, 3, 5, 7, 8, 10]
DORIAN = [0, 2, 3, 5, 7, 9, 10]
MAJOR = [0, 2, 4, 5, 7, 9, 11]
PHRYG = [0, 1, 3, 5, 7, 8, 10]


def drums_bar(s, b0, kicks_at, kicks, snares_at, k, sn, hats=None, hc=None, ho=None, loose=0.003):
    for q in kicks_at:
        s.add("drum", b0 + q, k, 0.95)
        kicks.append(b0 + q)
    for q in snares_at:
        s.add("snare", b0 + q, sn, 0.5, 0.0, 0.002)
    for q, g, o in (hats or []):
        s.add("drum", b0 + q, ho if o else hc, g, 0.28 if o else -0.25, loose)


def fill(s, b0, big=True):
    for q, m in [(10, 55), (11, 52), (12, 50), (13, 48), (14, 45), (15, 41)]:
        s.add("drum", b0 + q, tom(m), 0.6 if big else 0.35, (12.5 - q) * 0.2, 0.004)


def make_race():
    """128 BPM, E minor: driving electronic rock-synth."""
    bars = 48            # 90 s
    s = Song(128, bars, 1)
    prog = [(28, [52, 55, 59, 64]), (36, [52, 55, 60, 64]), (31, [50, 55, 59, 62]), (26, [50, 54, 57, 62])]
    hook = motif(np.random.default_rng(11), [c for _, c in prog], MINOR, 52, 2, [0.35, 0.3, 0.25, 0.1])
    answer = motif(np.random.default_rng(12), [c for _, c in prog], MINOR, 52, 2, [0.2, 0.2, 0.4, 0.2], 71, 90)
    k, sn, hc, ho, cr = kick(1.0), snare(41), hat(), hat(True), crash()
    kicks = []
    for bar in range(bars):
        b0 = bar * 16
        root, chord = prog[(bar // 2) % 4]
        sec = bar // 8           # 0 intro, 1 verse, 2 hook, 3 break, 4 hook, 5 finale
        i = bar % 8
        hats16 = [(q, 0.55 if q % 4 == 2 else (0.34 if q % 2 == 0 else 0.2), q % 4 == 2 and sec in (2, 4, 5)) for q in range(16)]
        if sec == 0:
            drums_bar(s, b0, [0, 4, 8, 12] if i >= 4 else [0, 8], kicks, [], k, sn, hats16[::2] if i >= 2 else [], hc, ho)
        elif sec == 3:
            drums_bar(s, b0, [0, 10] if i >= 4 else [], kicks, [8] if i >= 4 else [], k, sn, hats16[::4], hc, ho)
        else:
            drums_bar(s, b0, [0, 4, 8, 12] + ([14] if bar % 4 == 3 else []), kicks, [4, 12], k, sn, hats16, hc, ho)
        if i == 7:
            fill(s, b0, sec != 0)
        if i == 0 and bar:
            s.add("fx", b0, cr, 0.3)
        low = root + 12 if root < 30 else root
        if sec in (1, 2, 4, 5):
            for q, iv in [(0, 0), (2, 0), (3, 12), (6, 0), (8, 0), (10, 0), (11, 12), (14, 7)]:
                s.add("bass", b0 + q, synth_bass(low + iv, s.dur(1.4), 0.35 if sec == 1 else 0.8, s.rng), 0.6, 0, 0.0015)
                s.add("sub", b0 + q, sub_bass(low, s.dur(1.4)), 0.45)
        else:
            s.add("sub", b0, sub_bass(low, s.dur(15)), 0.5)
        order = [0, 1, 2, 3, 2, 1, 3, 2, 0, 2, 1, 3, 2, 3, 1, 2]
        cut = [900 + 350 * i, 2600, 4200, 1200 + 500 * i, 4600, 5500][sec]
        for q in range(16):
            m = chord[order[q]] + (12 if sec >= 2 else 0)
            s.add("arp", b0 + q, pluck(m, s.dur(1.1), cut, s.rng), 0.13 if sec in (0, 3) else 0.085,
                  0.45 * (-1) ** q, 0.002)
        if bar % 2 == 0:
            pad(s, "pad", b0, chord, 32, [800, 1500, 2600, 2400, 3000, 3600][sec], 0.42 if sec in (0, 3) else 0.3)
    for start, m_, g in ((16, hook, 0.2), (32, hook, 0.2), (40, answer, 0.19), (8, answer, 0.08), (24, hook, 0.09)):
        for st, m, ln in m_:
            at = start * 16 + st
            s.add("lead", at, lead(m, s.dur(ln * 0.92), s.rng), g, 0.0, 0.003)
            if start >= 32 and ln >= 4:
                s.add("lead", at, lead(m - 12, s.dur(ln * 0.92), s.rng, 2500), g * 0.5, -0.35)
    for b in (14, 30, 46):
        s.add("fx", b * 16, riser(s.dur(32)), 0.3)
    return mix_down(s, kicks, 0.62, 1.7, -14.5)


def make_race2():
    """150 BPM broken beat, F# dorian: faster and more restless than the first."""
    bars = 52            # 83 s
    s = Song(150, bars, 2, 0.06)
    prog = [(30, [54, 57, 61, 64]), (35, [54, 57, 59, 63]), (33, [52, 57, 61, 64]), (28, [52, 56, 59, 63])]
    hook = motif(np.random.default_rng(31), [c for _, c in prog], DORIAN, 54, 2, [0.45, 0.35, 0.15, 0.05], 66, 85)
    k, sn, hc, ho, cr = kick(1.3, 10), snare(48, 210, 0.26, 22), hat(False, 49), hat(True, 50), crash(51)
    kicks = []
    for bar in range(bars):
        b0 = bar * 16
        root, chord = prog[(bar // 2) % 4]
        sec = bar // 8
        i = bar % 8
        hats = [(q, 0.45 if q % 4 == 0 else (0.3 if q % 2 == 0 else 0.17), q == 14 and bar % 2 == 1) for q in range(16)]
        if sec in (0, 4):
            drums_bar(s, b0, [0] if i < 4 else [0, 10], kicks, [8] if i >= 4 else [], k, sn, hats[::2], hc, ho)
        else:
            ks = [0, 10] if bar % 2 == 0 else [0, 2, 9, 11]
            drums_bar(s, b0, ks, kicks, [4, 12], k, sn, hats, hc, ho)
            if bar % 4 == 3:
                for q in (7, 9, 15):
                    s.add("snare", b0 + q, sn, 0.16, 0.1, 0.004)
        if i == 7:
            fill(s, b0)
        if i == 0 and bar:
            s.add("fx", b0, cr, 0.28)
        low = root + 12 if root < 32 else root
        if sec not in (0, 4):
            for q, ln, iv in [(0, 6, 0), (7, 2, 0), (10, 4, 12 if bar % 2 else 7), (14, 2, 0)]:
                s.add("bass", b0 + q, reese(low + iv, s.dur(ln * 0.95), 0.25 + 0.6 * (i / 8), s.rng), 0.55, 0, 0.001)
                s.add("sub", b0 + q, sub_bass(low, s.dur(ln * 0.9)), 0.55)
        else:
            s.add("sub", b0, sub_bass(low, s.dur(14)), 0.45)
        for q in range(0, 16, 1 if sec in (2, 5, 6) else 2):
            m = chord[[0, 2, 3, 1][(q // (1 if sec in (2, 5, 6) else 2)) % 4]] + 12
            s.add("arp", b0 + q, pluck(m, s.dur(1.2), 1200 + 3800 * (0.5 + 0.5 * np.sin(bar / 8 * np.pi)), s.rng),
                  0.1, 0.55 * (-1) ** q, 0.002)
        if bar % 2 == 0:
            pad(s, "pad", b0, chord, 32, 1300 if sec in (0, 4) else 2400, 0.4 if sec in (0, 4) else 0.26, 0.2)
    for start in (16, 40, 44):
        for st, m, ln in hook:
            if start == 44 and st >= 64:
                continue
            s.add("lead", start * 16 + st, lead(m + (0 if start < 40 else 12), s.dur(ln * 0.85), s.rng, 5000), 0.16, 0, 0.003)
    for b in (6, 14, 38):
        s.add("fx", b * 16, riser(s.dur(32)), 0.3)
    return mix_down(s, kicks, 0.5, 1.3, -14.5)


def make_chase():
    """156 BPM, D phrygian: ostinato, toms and a growl; tense."""
    bars = 52            # 80 s
    s = Song(156, bars, 3)
    prog = [(26, [50, 53, 57]), (26, [50, 53, 58]), (27, [51, 55, 58]), (24, [48, 51, 55])]
    hook = motif(np.random.default_rng(41), [c for _, c in prog], PHRYG, 50, 2, [0.15, 0.2, 0.35, 0.3], 62, 79)
    k, sn, hc, ho, cr = kick(1.6, 9), snare(58, 170), hat(False, 59), hat(True, 60), crash(61)
    kicks = []
    ost = [0, 0, 12, 0, 1, 0, 12, 0, 0, 7, 12, 0, 1, 0, 8, 7]
    for bar in range(bars):
        b0 = bar * 16
        root, chord = prog[(bar // 2) % 4]
        sec = bar // 8
        i = bar % 8
        low = root + 12
        if sec != 3:
            ks = [0, 3, 8, 11] if sec in (1, 4) else ([0, 4, 8, 12] if sec >= 2 else [0, 8])
            hats = [(q, 0.4 if q % 4 == 0 else 0.22, q % 8 == 6) for q in range(16)]
            drums_bar(s, b0, ks, kicks, [4, 12] if sec else [], k, sn, hats, hc, ho)
        for q, m in ((2, 43), (6, 43), (10, 45), (14, 41), (15, 41)):
            if sec in (0, 3, 5) or (bar % 4 == 3):
                s.add("drum", b0 + q, tom(m), 0.42, -0.5 if q < 8 else 0.5, 0.005)
        if i == 7:
            fill(s, b0)
        if i == 0 and bar:
            s.add("fx", b0, cr, 0.3)
        cut = 500 + 2600 * ([0.1 + i / 16, 0.55, 0.8, 0.15 + i / 10, 0.7, 0.9, 1.0][sec])
        for q in range(16):
            s.add("arp", b0 + q, synth_bass(low + 12 + ost[q], s.dur(0.9), cut / 3000, s.rng), 0.2 if q % 4 == 0 else 0.13,
                  0.25 * (-1) ** q, 0.0015)
        for q in (0, 8):
            s.add("sub", b0 + q, sub_bass(low, s.dur(7)), 0.6)
            if sec in (2, 4, 5, 6):
                s.add("bass", b0 + q, reese(low + 12, s.dur(7), 0.35 + 0.3 * (q == 8), s.rng), 0.4)
        if bar % 2 == 0:
            pad(s, "pad", b0, [m + 12 for m in chord], 32, 900 if sec in (0, 3) else 1800, 0.33, 0.8)
    for start in (16, 32, 40):
        for st, m, ln in hook:
            at = start * 16 + st
            s.add("lead", at, lead(m, s.dur(ln * 0.9), s.rng, 2800), 0.17, 0, 0.003)
            if start == 40:
                s.add("lead", at, lead(m + 12, s.dur(ln * 0.6), s.rng), 0.08, 0.4)
    for b in (6, 14, 30, 46):
        s.add("fx", b * 16, riser(s.dur(32)), 0.33)
    return mix_down(s, kicks, 0.55, 1.5, -14.5)


def make_menu():
    """94 BPM, A minor synth evening."""
    bars = 32            # 82 s
    s = Song(94, bars, 4, 0.08)
    prog = [(33, [57, 60, 64, 71]), (29, [57, 60, 64, 65]), (36, [55, 60, 64, 71]), (31, [55, 59, 62, 64])]
    hook = motif(np.random.default_rng(51), [c for _, c in prog], MINOR, 57, 2, [0.1, 0.2, 0.4, 0.3], 69, 86)
    k, sn, hc, sh = kick(0.4, 10), snare(55, 175, 0.4, 13), hat(False, 56), shaker()
    kicks = []
    for bar in range(bars):
        b0 = bar * 16
        root, chord = prog[(bar // 2) % 4]
        sec = bar // 8
        if bar % 2 == 0:
            pad(s, "pad", b0, chord, 32, 1100 + 500 * sec, 0.42, 0.7, 1.0)
        low = root + 12 if root < 33 else root
        for q, ln, iv in [(0, 6, 0), (7, 2, 0), (10, 5, 12 if bar % 2 else 7)]:
            s.add("bass", b0 + q, synth_bass(low + iv, s.dur(ln), 0.12, s.rng), 0.4, 0, 0.004)
            s.add("sub", b0 + q, sub_bass(low, s.dur(ln)), 0.35)
        for j, q in enumerate(range(0, 16, 2)):
            m = chord[[0, 2, 1, 3, 2, 3, 1, 2][j]] + 12
            s.add("arp", b0 + q, pluck(m, s.dur(2), 1500 + 900 * np.sin(bar / bars * 2 * np.pi), s.rng), 0.1,
                  0.5 * (-1) ** j, 0.004)
        if sec >= 1:
            drums_bar(s, b0, [0, 10] if bar % 2 == 0 else [0, 7, 10], kicks, [4, 12],
                      lp(k, 3000), sn * 0.6, [(q, 0.3, False) for q in range(2, 16, 4)], hc, hc)
            for q in range(16):
                s.add("drum", b0 + q, sh, 0.25 if q % 4 == 2 else 0.12, 0.4, 0.004)
    for start, g in ((8, 0.14), (24, 0.16)):
        for st, m, ln in hook:
            s.add("lead", start * 16 + st, keys(m, s.dur(ln * 1.8)), g, 0.0, 0.008)
    for st, m, ln in hook:
        if ln >= 4:
            s.add("lead", 16 * 16 + st, lead(m - 12, s.dur(ln), s.rng, 1800), 0.09, 0.0, 0.006)
    return mix_down(s, kicks, 0.3, 2.6, -17.5, -3.0, 0.36)


def make_story():
    """76 BPM, C minor: slow and cinematic, keys over deep pads."""
    bars = 28            # 88 s
    s = Song(76, bars, 5)
    prog = [(36, [55, 60, 63, 67]), (32, [56, 60, 63, 67]), (41, [56, 60, 65, 68]), (31, [55, 59, 62, 67])]
    theme = motif(np.random.default_rng(61), [c for _, c in prog], MINOR, 48, 2, [0.05, 0.15, 0.35, 0.45], 63, 82)
    k, sn = kick(0.2, 5), snare(65, 150, 0.6, 8)
    kicks = []
    for bar in range(bars):
        b0 = bar * 16
        root, chord = prog[(bar // 2) % 4]
        if bar % 2 == 0:
            pad(s, "pad", b0, chord, 32, 700 + 90 * min(bar, 20), 0.5, 1.4, 1.6)
        s.add("sub", b0, sub_bass(root if root >= 31 else root + 12, s.dur(15)), 0.4)
        for j, q in enumerate((0, 6, 10)):
            s.add("arp", b0 + q, keys(chord[(j + bar) % 4], s.dur(8)), 0.13, 0.4 * (j - 1), 0.012)
        if 8 <= bar < 24:
            drums_bar(s, b0, [0] if bar < 16 else [0, 11], kicks, [8], k, sn * 0.55)
            for q in (4, 7, 12, 14):
                s.add("drum", b0 + q, tom(38), 0.2 if bar < 16 else 0.3, -0.3 if q < 8 else 0.3, 0.006)
        if bar in (15, 23):
            s.add("fx", b0, riser(s.dur(16), 45), 0.18)
        if bar in (16, 24):
            s.add("fx", b0, crash(66), 0.22)
    for start, inst, g in ((4, "keys", 0.22), (12, "keys", 0.2), (16, "lead", 0.11), (20, "lead", 0.12)):
        for st, m, ln in theme:
            if st >= 8 * 16 or (start in (12, 16) and st >= 4 * 16):
                continue
            x = keys(m, s.dur(ln * 2)) if inst == "keys" else lead(m, s.dur(ln), s.rng, 2200)
            s.add("lead", start * 16 + st, x, g, 0.0, 0.015)
    return mix_down(s, kicks, 0.2, 3.4, -18.0, -3.0, 0.45)


def make_free():
    """104 BPM, G major sevenths: relaxed cruising."""
    bars = 36            # 83 s
    s = Song(104, bars, 6, 0.12)
    prog = [(31, [55, 59, 62, 66]), (28, [55, 59, 62, 64]), (36, [55, 59, 60, 64]), (38, [57, 60, 62, 66])]
    hook = motif(np.random.default_rng(71), [c for _, c in prog], MAJOR, 55, 2, [0.25, 0.3, 0.3, 0.15], 67, 84)
    k, sn, hc, ho, sh = kick(0.5, 11), rim(), hat(False, 72), hat(True, 73), shaker(74)
    kicks = []
    for bar in range(bars):
        b0 = bar * 16
        root, chord = prog[(bar // 2) % 4]
        sec = bar // 6
        low = root + 12 if root < 33 else root
        if sec >= 1 or bar >= 2:
            drums_bar(s, b0, [0, 8, 11] if bar % 2 else [0, 8], kicks, [4, 12], k, sn * 1.4,
                      [(q, 0.34 if q % 4 == 2 else 0.18, q == 14) for q in range(0, 16, 2)], hc, ho, 0.005)
            for q in range(16):
                s.add("drum", b0 + q, sh, 0.22 if q % 4 == 2 else 0.1, -0.45, 0.005)
        for q, ln, iv in [(0, 3, 0), (3, 3, 12), (8, 2, 7), (11, 2, 0), (14, 2, 10)]:
            s.add("bass", b0 + q, synth_bass(low + iv, s.dur(ln * 0.8), 0.22, s.rng), 0.42, 0, 0.005)
            s.add("sub", b0 + q, sub_bass(low, s.dur(ln * 0.8)), 0.3)
        for q in (2, 6, 7, 11):
            for j, m in enumerate(chord):
                s.add("arp", b0 + q, keys(m, s.dur(1.6)), 0.05, (j - 1.5) * 0.35, 0.006)
        if bar % 2 == 0:
            pad(s, "pad", b0, chord, 32, 1600, 0.24, 0.8, 0.9)
    for start, g in ((6, 0.13), (18, 0.14), (28, 0.13)):
        for st, m, ln in hook:
            inst = pluck(m, s.dur(ln), 3500, s.rng) if start != 18 else lead(m, s.dur(ln * 0.9), s.rng, 2600)
            s.add("lead", start * 16 + st, inst, g * (1.4 if start != 18 else 1.0), 0.0, 0.007)
    return mix_down(s, kicks, 0.28, 1.9, -17.0, -2.5, 0.3)


def make_music():
    for name, fn in [("menu", make_menu), ("race", make_race), ("race2", make_race2), ("chase", make_chase),
                     ("story", make_story), ("free", make_free)]:
        save("music_" + name, fn(), 2.0)
        print("  music", name)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for w in sys.argv[1:] or ["engine", "tyre", "fx", "music"]:
        {"engine": make_engine, "tyre": make_tyre, "fx": make_fx, "music": make_music}[w]()
        print("done", w)
