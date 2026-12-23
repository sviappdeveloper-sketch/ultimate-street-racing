#!/usr/bin/env python3
"""Builds every sound of Ultimate Street Racing into assets/audio.

    python3 tools/make_audio.py [engine] [fx] [ui] [music]      # default: all

Engines, effects, ambiences and music are cut from real CC0 / CC BY recordings and tracks (every file
is listed with its licence in CREDITS.md). Only interface beeps and jingles are synthesised.
Sources are public GitHub repositories cloned side by side into $USR_SRC (default /home/claude/audio_src):
350Chev, mellow-road, tactical-racer, ultiRace, BILIBILI-THEFT-AUTO, horizon-open-roads, sendit, ten-tides-game.
Engine loops also need cabin-tones in $USR_REC (default /home/claude/tools/rec).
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
SRC = os.environ.get("USR_SRC", "/home/claude/audio_src")
CT = os.path.join(REC, "cabin-tones/recordings/")
MR = os.path.join(REC, "mellow-road/public/sounds/")
CHEV = os.path.join(SRC, "350Chev/sounds/")
BTA = os.path.join(SRC, "BILIBILI-THEFT-AUTO/desktop/app/game/audio/sfx/")
SEND = os.path.join(SRC, "sendit/assets/sfx/")
TIDE = os.path.join(SRC, "ten-tides-game/apps/client/public/sfx/")
TRM = os.path.join(SRC, "tactical-racer/assets/audio/music/")
ULT = os.path.join(SRC, "ultiRace/godot/assets/audio/music/")


def db(x):
    return 10.0 ** (x / 20.0)


def rms_db(x):
    return 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-12)


def load(path, ch=1):
    b = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", str(ch), "-ar", str(SR), "-f", "f32le", "-"],
                       capture_output=True, check=True).stdout
    x = np.frombuffer(b, np.float32).astype(float)
    return x if ch == 1 else x.reshape(-1, ch)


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


def band(x, lo=0.0, hi=0.0):
    f = freqs(len(x))
    h = np.ones(len(f))
    if lo:
        h *= h_hp(f, lo, 3)
    if hi:
        h *= h_lp(f, hi, 3)
    return cfilt(x, h)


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


def save(name, x, q=4.0, rate=None):
    """OGG Vorbis (exact sample length, so loops stay loops)."""
    tmp = os.path.join(OUT, "_tmp.wav")
    write_wav(tmp, x)
    how = ["-b:a", rate] if rate else ["-q:a", str(q)]
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", tmp, "-c:a", "libvorbis", *how,
                    "-map_metadata", "-1", "-fflags", "+bitexact", os.path.join(OUT, name + ".ogg")], check=True)
    os.remove(tmp)


# ================================================================ engines
# recording -> (path, rpm of the take; checked against its dominant engine order)
RECS = {
    "v10_idle": (CT + "v10a_idle", 1602), "v10_rev": (CT + "v10a_rev", 3735),
    "v8f_idle": (CT + "v8f_idle", 1087), "v8f_rev": (CT + "v8f_rev", 1657), "v8f_hi": (CT + "v8f_hi", 4342),
    "v8_idle": (CT + "v8x57_idle", 805), "v8_rev": (CT + "v8x57_rev", 1444), "v8_bb": (CT + "v8xbb_rev", 2265),
    "v8_sc": (CT + "v8xsc_hi", 6478),
    "i6_idle": (MR + "i6_idle", 757), "i6_rev": (MR + "i6t_rev", 3530),
    "i4_off_lo": (CT + "190e_off_idle", 1029), "i4_off_mid": (CT + "190e_off_mid", 2432),
    "i4_off_hi": (CT + "190e_off_high", 6297), "i4_on_mid": (CT + "190e_on_mid", 2556),
    "i4_on_hi": (CT + "190e_on_high", 6205),
    "f4_idle": (CT + "f4t_idle", 722), "f4_rev": (CT + "f4_rev", 5475),
    "f6_a": (CT + "f1_v6_a", 3768), "f6_b": (CT + "f1_v6_b", 5715), "f6_c": (CT + "f1_v6_c", 7037),
    "f8_a": (CT + "f1_v8_a", 7141), "f8_b": (CT + "f1_v8_b", 8048),
}
# set -> (cylinders, [(loop rpm, on-load take, real off-load take or None)])
# Neighbours are at most 1.36x apart. scripts/audio/car_audio.gd holds the same rpm lists.
SETS = {
    "v10": (10, [(1500, "v10_idle"), (1950, "v10_idle"), (2600, "v10_rev"), (3500, "v10_rev"), (4650, "v10_rev"),
                 (6150, "v10_rev"), (8100, "v10_rev")]),
    "v8f": (8, [(1087, "v8f_idle"), (1450, "v8f_rev"), (1950, "v8f_rev"), (2600, "v8f_rev"), (3450, "v8f_hi"),
                (4550, "v8f_hi"), (6050, "v8f_hi"), (7900, "v8f_hi")]),
    "v8m": (8, [(805, "v8_idle"), (1080, "v8_idle"), (1444, "v8_rev"), (1900, "v8_bb"), (2500, "v8_bb"),
                (3350, "v8_bb"), (4450, "v8_sc"), (5900, "v8_sc")]),
    "i6t": (6, [(800, "i6_idle"), (1080, "i6_idle"), (1450, "i6_idle"), (1950, "i6_rev"), (2600, "i6_rev"),
                (3500, "i6_rev"), (4700, "i6_rev"), (6250, "i6_rev")]),
    "i4": (4, [(1029, "i4_off_lo", "i4_off_lo"), (1380, "i4_on_mid", "i4_off_lo"), (1850, "i4_on_mid", "i4_off_mid"),
               (2480, "i4_on_mid", "i4_off_mid"), (3300, "i4_on_mid", "i4_off_mid"),
               (4400, "i4_on_hi", "i4_off_hi"), (5500, "i4_on_hi", "i4_off_hi"),
               (6300, "i4_on_hi", "i4_off_hi")]),
    "f4": (4, [(750, "f4_idle"), (1000, "f4_idle"), (1340, "f4_idle"), (1800, "f4_rev"), (2400, "f4_rev"),
               (3200, "f4_rev"), (4250, "f4_rev"), (5800, "f4_rev")]),
    "f1v6": (6, [(3000, "f6_a"), (3950, "f6_a"), (5200, "f6_b"), (6900, "f6_c"), (9300, "f6_c")]),
    "f1v8": (8, [(3950, "f8_a"), (5200, "f8_a"), (6900, "f8_a"), (9100, "f8_b"), (11000, "f8_b")]),
}
RANGE = {"v10": (1400, 8500), "v8f": (1050, 8500), "v8m": (800, 6400), "i6t": (800, 7400),
         "i4": (950, 7500), "f4": (750, 7200), "f1v6": (3000, 11500), "f1v8": (3800, 12500)}
BANDS = 31.5 * 2 ** (np.arange(0, 28) / 3.0)


def resample_loop(x, ratio):
    """Periodic resampling: the loop played `ratio` times faster, as a new loop."""
    m = int(round(len(x) / ratio))
    s = np.fft.rfft(x)
    t = np.zeros(m // 2 + 1, complex)
    k = min(len(s), len(t))
    t[:k] = s[:k]
    t[-1] = t[-1].real
    return np.fft.irfft(t, m) * m / len(x)


def periodic(x, rpm):
    """Loop of the recording itself: a whole number of engine cycles, length tuned by waveform
    correlation, the tail cross-faded over the head. Returns (loop, its exact rpm)."""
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
    a = np.linspace(0, 1, xf)
    b = 1 - a
    body[:xf] = (body[:xf] * a + x[margin + ln:margin + ln + xf] * b) / np.sqrt(a * a + b * b + 2 * a * b * max(corr, 0.0))
    return body, k * 120.0 * SR / ln


def lengthen(x, rpm, secs, seed):
    """A longer circular loop without a repeating pattern: overlapping grains of whole engine cycles,
    taken from changing places of x, each one aligned (by correlation) to continue the previous one."""
    if len(x) >= secs * SR:
        return x.copy()
    rng = np.random.default_rng(seed)
    n = len(x)
    cyc = n / max(1, round(n / SR * rpm / 120.0))
    hop_c = max(1, int(round(0.09 * SR / cyc)))          # grain hop: whole cycles, about 90 ms
    count = max(4, int(round(secs * SR / (hop_c * cyc))))
    hop = int(round(hop_c * cyc))
    m = hop * count
    win = np.sin(np.linspace(0, np.pi, 2 * hop, endpoint=False)) ** 2
    ring = np.concatenate([x, x, x])
    out = np.zeros(m)
    used = []
    reach = int(cyc * 0.5)
    pos = 0
    ncyc = max(1, int(round(n / cyc)))
    for i in range(count):
        if i == 0:
            pos = n
        else:
            want = ring[(pos + hop - n) % n + n:][:hop]          # how the last grain would go on
            best = (-9.0, pos)
            picks = rng.permutation(ncyc)[:8]
            for k in picks:
                base = n + int(round(k * cyc))
                if any(abs((base - u + n // 2) % n - n // 2) < cyc for u in used[-4:]):
                    continue
                seg = ring[base - reach:base + reach + hop]
                c = np.correlate(seg, want, "valid")
                e = np.sqrt(np.convolve(seg ** 2, np.ones(hop), "valid") * np.sum(want ** 2)) + 1e-12
                j = int(np.argmax(c / e))
                score = c[j] / e[j] + rng.random() * 0.03
                if score > best[0]:
                    best = (score, base - reach + j)
            pos = (best[1] - n) % n + n
        used.append(pos)
        out[(i * hop + np.arange(2 * hop)) % m] += ring[pos:pos + 2 * hop] * win
    return out


def band_levels(x):
    f = freqs(len(x))
    p = np.abs(np.fft.rfft(x)) ** 2
    out = []
    for c in BANDS:
        sel = (f >= c * 2 ** -0.33) & (f < c * 2 ** 0.33)
        out.append(10 * np.log10(np.mean(p[sel]) + 1e-9) if sel.any() else -90.0)
    return np.array(out) - rms_db(x)


def overrun(on, rpm, cyl, seed):
    """Coasting version of an on-load loop: same phase, so the two cross-fade cleanly. Darker,
    softer, a little uneven. Nothing synthetic is added."""
    rng = np.random.default_rng(seed)
    n = len(on)
    f = freqs(n)
    x = cfilt(on, h_lp(f, 900 + rpm * 0.35, 1) * (1 + 0.35 * h_lp(f, 220, 2)))
    k = max(4, int(round(n / SR * rpm / 120.0 * cyl / 2.0)))
    g = np.clip(rng.normal(1.0, 0.14, k), 0.65, 1.35)
    return x * np.interp(np.arange(n) / n * k, np.arange(k + 1), np.concatenate([g, g[:1]]))


def make_engine():
    for old in os.listdir(OUT):
        if old.startswith("eng_"):
            os.remove(os.path.join(OUT, old))
    src, true_rpm = {}, {}
    for k, v in RECS.items():
        src[k], true_rpm[k] = periodic(load(v[0] + ".mp3"), v[1])
    for sname, (cyl, loops) in SETS.items():
        lo, hi = RANGE[sname]
        made = {}
        for side, col in (("on", 1), ("off", 2)):
            if side == "off" and len(loops[0]) < 3:
                continue
            raw = []
            for i, spec in enumerate(loops):
                rpm, key = spec[0], spec[col]
                y = resample_loop(src[key], rpm / true_rpm[key])
                raw.append(lengthen(y, rpm, 2.6, 500 + i))
            # gentle matching EQ (at most +-4 dB) so that different takes do not jump in colour
            levels = np.array([band_levels(x) for x in raw])
            target = levels.mean(axis=0)
            for i, x in enumerate(raw):
                rpm = loops[i][0]
                corr = np.clip((target - levels[i]) * 0.4, -4, 4)
                f = freqs(len(x))
                g = np.interp(np.log(np.maximum(f, 20)), np.log(BANDS), corr)
                x = cfilt(x, db(g) * h_hp(f, 25, 3) * (1 + 0.3 * h_lp(f, 180, 2)))
                u = np.clip((rpm - lo) / (hi - lo), 0, 1)
                made[(i, side)] = x
                save("eng_%s_%d_%s" % (sname, i, side), level(x, -18.0 + 3.0 * u - (3.0 if side == "off" else 0.0), -2.0), 6.0)
        if len(loops[0]) < 3:
            for i, spec in enumerate(loops):
                rpm = spec[0]
                u = np.clip((rpm - lo) / (hi - lo), 0, 1)
                off = overrun(made[(i, "on")], rpm, cyl, 900 + i)
                save("eng_%s_%d_off" % (sname, i), level(off, -18.0 + 3.0 * u - 4.0, -2.0), 6.0)


# ================================================================ effects from recordings
def cut(path, at=0.0, secs=0.0, onset=False):
    x = load(path)
    if onset:
        a = np.abs(x)
        at = max(0.0, int(np.argmax(a > a.max() * 0.12)) / SR - 0.005)
    i = int(at * SR)
    j = i + int(secs * SR) if secs else len(x)
    return x[i:j].copy()


def mix(*parts):
    """(samples, start seconds, gain) ..."""
    n = max(int(at * SR) + len(x) for x, at, _ in parts)
    out = np.zeros(n)
    for x, at, g in parts:
        i = int(at * SR)
        out[i:i + len(x)] += x * g
    return out


def norm(x):
    return x / (np.max(np.abs(x)) + 1e-12)


def pitched(x, ratio):
    return np.interp(np.arange(0, len(x) - 1, ratio), np.arange(len(x)), x)


def loop_of(x, xf_secs=0.3):
    """Equal-power cross-fade of the tail into the head."""
    xf = min(int(xf_secs * SR), len(x) // 3)
    body = x[:-xf].copy()
    u = np.linspace(0, 1, xf)
    body[:xf] = body[:xf] * np.sin(u * np.pi / 2) + x[-xf:] * np.cos(u * np.pi / 2)
    return body


def evened(x, win=0.12, amount=0.8):
    """Flatten the slow level changes of a take, so a loop of it does not pulse."""
    k = int(win * SR)
    e = np.sqrt(np.convolve(x ** 2, np.ones(k) / k, "same")) + 1e-6
    return x * (np.median(e) / e) ** amount


def steady(path, secs):
    """The most even, loud enough stretch of a take."""
    x = load(path)
    n, h = int(secs * SR), SR // 4
    r = np.array([rms_db(x[i:i + h]) for i in range(0, len(x) - h, h)])
    k = max(1, n // h)
    if len(r) <= k:
        return x[:n]
    score = [np.mean(r[i:i + k]) - 2.0 * np.std(r[i:i + k]) for i in range(len(r) - k)]
    i = int(np.argmax(score)) * h
    return x[i:i + n].copy()


def shot(name, x, peak_db=-3.0, fo=0.08, q=4.0):
    x = x - np.mean(x)
    save(name, fade(peak(x, peak_db), 0.001, min(fo, len(x) / SR / 2)), q)


def loop(name, x, rms, q=3.0):
    save(name, level(x, rms, -2.0), q)


def make_fx():
    skid = loop_of(evened(cut(BTA + "tire_skid_loop.ogg"), 0.15, 0.6), 0.25)
    loop("skid", band(skid, 150), -18, 4)
    loop("skid_low", band(resample_loop(np.roll(skid, len(skid) // 2), 0.82), 100), -19, 4)
    squeal = loop_of(evened(cut(BTA + "tire_screech_3.ogg", 0.1, 1.1), 0.1, 0.8), 0.2)
    loop("scrub", band(resample_loop(squeal, 0.72), 120, 2200), -21)
    road = load(SEND + "road_roar_loop.wav")[: 7 * SR]
    loop("road", band(loop_of(road, 0.5), 35), -20)
    loop("wind", loop_of(load(SEND + "wind_loop.wav"), 0.6), -20)
    rain = steady(BTA + "amb_rain.ogg", 9.0)
    loop("rain", loop_of(rain, 0.8), -22)
    loop("wet", band(loop_of(evened(steady(BTA + "amb_rain.ogg", 4.0), 0.1, 0.5), 0.4), 900), -21)
    gravel = steady(os.path.join(SRC, "horizon-open-roads/public/assets/audio/gravel.wav"), 2.6)
    loop("kerb", band(loop_of(gravel, 0.3), 50, 3500), -18)
    loop("scrape_1", loop_of(evened(cut(BTA + "crash_rail.ogg", 0.12, 2.1), 0.15, 0.8), 0.3), -17)
    loop("scrape_2", loop_of(evened(resample_loop(cut(BTA + "crash_rail.ogg", 0.5, 1.6), 0.8), 0.1, 0.8), 0.3), -17)
    # nitro: compressed gas leaving a nozzle
    gas = [cut(CHEV + "n2o%d.mp3" % i) for i in range(1, 5)]
    body = np.concatenate([g[int(0.12 * SR):int(0.55 * SR)] for g in gas])
    loop("nitro", loop_of(evened(body, 0.06, 0.9), 0.25), -16, 4)
    als = [norm(cut(CHEV + "als%d.mp3" % i, onset=True)) for i in range(1, 5)]
    shot("nitro_start", mix((als[0], 0, 0.9), (norm(gas[0]), 0.02, 0.8), (norm(gas[1]), 0.3, 0.3)), -2, 0.3)
    shot("nitro_storm", mix((als[3], 0, 1.0), (als[1], 0.09, 0.7), (norm(gas[2]), 0.03, 0.9),
                            (norm(pitched(gas[0], 0.8)), 0.25, 0.7)), -1.5, 0.35)
    for i, src in enumerate((1, 3)):
        shot("blowoff_%d" % (i + 1), cut(CHEV + "bov%d.mp3" % src), -4, 0.15)
    for i in range(1, 5):
        x = cut(CT + "bf%d.mp3" % i, onset=True)
        shot("backfire_%d" % i, x, -2, 0.12)
    rng = np.random.default_rng(23)
    for v in (1, 2):
        parts, at = [], 0.0
        while at < 0.7:
            parts.append((pitched(als[rng.integers(0, 4)], rng.uniform(0.9, 1.3))[: int(0.12 * SR)], at,
                          rng.uniform(0.35, 1.0) * np.exp(-at * 1.5)))
            at += rng.uniform(0.05, 0.16)
        shot("crackle_%d" % v, mix(*parts), -3, 0.15)
    shot("shift", cut(BTA + "gear_shift_1.ogg", onset=True), -4, 0.1)

    light = [norm(cut(BTA + "crash_light_%d.ogg" % i, onset=True)) for i in (1, 2, 3)]
    heavy = [norm(cut(BTA + "crash_heavy_%d.ogg" % i, onset=True)) for i in (1, 2)]
    clank = [norm(cut(BTA + "crash_clank_%d.ogg" % i, onset=True)) for i in (1, 2)]
    glass = [norm(cut(BTA + "glass_shop_%d.ogg" % i, onset=True)) for i in (1, 2)]
    can = [norm(cut(BTA + "trashcan_%d.ogg" % i, onset=True)) for i in (1, 2, 3, 4)]
    for i in range(3):
        shot("hit_small_%d" % (i + 1), mix((light[i], 0, 1.0), (clank[i % 2], 0, 0.5)), -4, 0.15)
    shot("hit_big_1", mix((heavy[0][: int(1.8 * SR)], 0, 1.0), (clank[0], 0, 0.6)), -1.5, 0.4)
    shot("hit_big_2", mix((heavy[1][: int(1.8 * SR)], 0, 1.0), (light[0], 0, 0.5)), -1.5, 0.4)
    shot("hit_big_3", mix((clank[1], 0, 0.9), (light[2], 0, 1.0), (glass[0], 0.03, 0.6), (can[0], 0.18, 0.4)), -1.5, 0.3)
    shot("wreck_1", mix((heavy[0], 0, 1.0), (glass[1], 0.05, 0.6), (can[1], 0.6, 0.5), (light[1], 1.1, 0.4)), -1.5, 0.5)
    shot("wreck_2", mix((heavy[1], 0, 1.0), (heavy[0], 0.35, 0.6), (can[2], 0.9, 0.5), (glass[0], 1.0, 0.35)), -1.5, 0.5)
    shot("wreck_3", mix((heavy[0], 0, 0.9), (heavy[1], 0.12, 0.8), (glass[1], 0.4, 0.5), (can[0], 0.8, 0.5),
                        (can[3], 1.3, 0.35)), -1.5, 0.5)
    land = norm(cut(BTA + "land_1.ogg", onset=True))
    shot("land_1", mix((land, 0, 1.0), (light[0][: int(0.5 * SR)], 0.01, 0.35)), -3, 0.1)
    shot("land_2", mix((pitched(land, 0.85), 0, 1.0), (clank[1], 0.02, 0.35)), -3, 0.1)
    scrape = norm(cut(BTA + "crash_rail.ogg", 0.1, 0.45))
    shot("knock", mix((norm(cut(BTA + "hit_metal.ogg", onset=True)), 0, 1.0), (light[1], 0, 0.7)), -2, 0.2)
    shot("spike", mix((scrape, 0, 0.8), (clank[1], 0.15, 0.5), (norm(gas[3]), 0.4, 0.8)), -4, 0.2)
    shot("horn", cut(BTA + "horn_car_1.ogg", onset=True), -4, 0.08)

    wail = load(BTA + "siren_wail.ogg")
    loop("siren_a", band(loop_of(wail, 0.08), 300, 7000), -18, 3)
    loop("siren_b", band(load(BTA + "siren_yelp.ogg"), 300, 7000), -18, 3)
    loop("heli_far", band(load(BTA + "heli_loop.ogg"), 40, 1800), -22)
    city = steady(BTA + "amb_coast_day.ogg", 10.0)
    loop("city", loop_of(city, 1.0), -24)
    loop("sea", loop_of(cut(BTA + "amb_waves_near.ogg", 4.0, 13.0), 1.0), -23)
    gale = loop_of(steady(TIDE + "amb_wind_167684.mp3", 9.0), 1.0)
    loop("storm", gale, -20)
    loop("wind_storm", gale, -20)
    for i, f in enumerate(("one_thunder_534023", "one_thunder_840628")):
        x = cut(TIDE + f + ".mp3", onset=True, secs=0)[: int(5.0 * SR)]
        shot("thunder_%d" % (i + 1), x, -3, 1.2, 3)


# ================================================================ interface (synthesised beeps and jingles)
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


def thud(t, at, f0, f1, k, dec):
    tt, on = later(t, at)
    return sweep(tt, f0, f1, k) * np.exp(-tt * dec) * on * np.minimum(tt / 0.003, 1)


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


def fx_nitro_perfect():
    t = tl(0.8)
    rng = np.random.default_rng(60)
    ding = bell(t, 88, 7.0) * 0.5 + bell(np.maximum(t - 0.07, 0), 95, 6.0) * 0.45 * (t >= 0.07)
    rush = swept_noise(t, rng, 500, 6000, 0.35) * np.minimum(t / 0.08, 1) * np.exp(-np.maximum(t - 0.2, 0) * 6) * 0.28
    return peak(fade(np.tanh(ding + rush + sweep(t, 170, 60, 14) * np.exp(-t * 9) * 0.7), 0.002, 0.12), -3)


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


def make_ui():
    shots = {
        "click": fx_click(), "count": peak(beep(660, 0.36, 0.14), -6), "go": peak(beep(1320, 0.8, 0.4), -4),
        "nitro_perfect": fx_nitro_perfect(), "nitro_miss": fx_nitro_miss(), "bottle": fx_bottle(),
        "trick": fx_trick(), "chat": fx_chat(), "emp": fx_emp(), "shield": fx_shield(), "cash": fx_cash(),
        "radio_1": fx_radio(0), "radio_2": fx_radio(1),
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
    for k, v in shots.items():
        v = v - np.mean(v)
        if np.max(np.abs(v)) > db(-3.0):
            v = peak(v, -3.0)         # head room: Vorbis overshoots transients
        save(k, fade(v, 0.0005, 0.004))


# ================================================================ music
# name -> (track, wanted start s, wanted length s, tempo)
MUSIC = {
    "menu": (TRM + "synthwave/race_02_nightdriv3r.ogg", 19.0, 62.0, 166.7),
    "race": (ULT + "sunny.ogg", 8.6, 60.0, 170.0),
    "race2": (ULT + "neon.ogg", 8.0, 93.0, 165.0),
    "race3": (ULT + "frosty.ogg", 108.0, 84.0, 143.0),
    "race4": (TRM + "synthwave/menu_midnight_drive.ogg", 25.0, 90.0, 160.6),
    "chase": (ULT + "neon_final.ogg", 4.0, 90.0, 180.0),
    "story": (TRM + "rock/race_02_race_of_the_wasp.ogg", 3.0, 61.0, 160.5),
    "free": (TRM + "synthwave/race_03_drive.ogg", 3.0, 80.0, 139.7),
}


def frames(m, at, secs):
    """Coarse spectral frames, for comparing two places of a track."""
    x = m[int(at * SR):int((at + secs) * SR)]
    n, h = 2048, 1024
    fr = np.lib.stride_tricks.sliding_window_view(x, n)[::h] * np.hanning(n)
    s = np.log1p(20 * np.abs(np.fft.rfft(fr, axis=1))[:, :400])
    return (s - s.mean()).ravel()


def seam(mono, start, length, bpm):
    """A loop of whole bars whose two ends sound alike, refined to the sample by correlation."""
    bar = 240.0 / bpm
    best = (-9.0, start, length)
    nbars = int(round(length / bar))
    for db_ in np.arange(-3, 4):
        for shift in np.arange(-0.5, 0.51, 0.125) * bar:
            s = max(0.3, start + shift)
            ln = (nbars + db_) * bar
            for fine in np.arange(-0.04, 0.041, 0.01):
                l2 = ln + fine
                if l2 < 60.0 or (s + l2 + 2.0) * SR > len(mono):
                    continue
                a, b = frames(mono, s, 2.0), frames(mono, s + l2, 2.0)
                k = min(len(a), len(b))
                c = float(np.dot(a[:k], b[:k]) / (np.linalg.norm(a[:k]) * np.linalg.norm(b[:k]) + 1e-12))
                if c > best[0]:
                    best = (c, s, l2)
    c, s, ln = best
    i, n = int(s * SR), int(ln * SR)
    ref = mono[i:i + 8192]
    seg = mono[i + n - 600:i + n + 600 + 8192]
    j = int(np.argmax(np.correlate(seg, ref, "valid"))) - 600
    return i, n + j, c


def lufs(x):
    tmp = os.path.join(OUT, "_tmp_l.wav")
    write_wav(tmp, x)
    t = subprocess.run(["ffmpeg", "-hide_banner", "-i", tmp, "-af", "ebur128", "-f", "null", "-"],
                       capture_output=True, text=True).stderr.split("Summary:")[-1]
    os.remove(tmp)
    return float(t.split("I:")[1].split("LUFS")[0])


def limit(x, ceil_db=-3.0):
    """Smooth look-ahead peak limiter (stereo linked)."""
    from scipy.ndimage import maximum_filter1d, uniform_filter1d
    ceil = db(ceil_db)
    a = np.abs(x).max(axis=1)
    g = np.minimum(1.0, ceil / (maximum_filter1d(a, 441) + 1e-12))
    g = np.minimum(uniform_filter1d(g, 221, mode="wrap"), ceil / (a + 1e-12))
    return x * g[:, None]


def make_music():
    for name, (path, start, length, bpm) in MUSIC.items():
        x = load(path, 2)
        i, n, c = seam(x.mean(axis=1), start, length, bpm)
        body = x[i:i + n].copy()
        xf = int(0.03 * SR)              # the end runs into what stood before the start
        u = np.linspace(0, 1, xf)[:, None]
        body[-xf:] = body[-xf:] * np.cos(u * np.pi / 2) + x[i - xf:i] * np.sin(u * np.pi / 2)
        for _ in range(2):
            body = limit(body * db(-16.0 - lufs(body)))
        save("music_" + name, body, rate="112k")
        print("  music %-6s start %.2f s, %.2f s long, seam similarity %.2f" % (name, i / SR, n / SR, c))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for w in sys.argv[1:] or ["engine", "fx", "ui", "music"]:
        {"engine": make_engine, "fx": make_fx, "ui": make_ui, "music": make_music}[w]()
        print("done", w)
