#!/usr/bin/env python3
"""Objective checks of the game audio (nobody can listen on the build machine).

    godot --headless --audio-driver Dummy --path . res://tests/audio_render.tscn
    python3 tests/audio_analyze.py [directory of the previous synthetic loops]

Checks loop seams and levels of assets/audio, clicks in the recorded game mix, and compares the
recorded engine of every set with the original recordings (engine-order profile, tone/noise
ratio, amplitude modulation). Writes spectrograms to /tmp/audio_render/spectrograms.png.
"""
import glob
import os
import subprocess
import sys
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import make_audio as M  # noqa: E402

SR = 44100
RENDER = "/tmp/audio_render/"


def decode(path, ch=1):
    b = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", str(ch), "-ar", str(SR), "-f", "f32le", "-"],
                       capture_output=True, check=True).stdout
    return np.frombuffer(b, np.float32).astype(float)


def db(x):
    return 20 * np.log10(x + 1e-12)


def seams():
    """Jump and spectral click where a loop wraps, compared with the loop's own sample steps."""
    loops = [p for p in glob.glob(M.OUT + "/*.ogg") if os.path.basename(p).startswith(("eng_", "skid", "scrub", "road", "wet",
             "kerb", "wind", "intake", "turbo", "nitro.", "scrape", "rain", "storm", "city", "sea", "siren", "heli", "music"))]
    worst = []
    for p in loops:
        x = decode(p)
        d = np.abs(np.diff(x))
        jump = abs(x[0] - x[-1])
        # second difference around the wrap against its 99.9th percentile elsewhere
        y = np.concatenate([x[-64:], x[:64]])
        a2 = np.abs(np.diff(y, 2))[62:66].max()
        k = a2 / (np.percentile(np.abs(np.diff(x, 2)), 99.9) + 1e-9)
        worst.append((k, jump / (np.percentile(d, 99.9) + 1e-9), os.path.basename(p), a2 / (np.abs(x).max() + 1e-9)))
    worst.sort(reverse=True)
    bad = [w for w in worst if w[0] > 2.0 and w[3] > 0.02]
    print("loop seams: %d loops, worst wrap step / 99.9th percentile step: %.2f (%s); over 2x and above 2 %% of the peak: %d %s"
          % (len(loops), worst[0][0], worst[0][2], len(bad), [w[2] for w in bad]))
    total = sum(os.path.getsize(p) for p in glob.glob(M.OUT + "/*.ogg"))
    peaks = [np.abs(decode(p)).max() for p in glob.glob(M.OUT + "/*.ogg")]
    loud = [os.path.basename(p) for p, v in zip(glob.glob(M.OUT + "/*.ogg"), peaks) if v > 0.999]
    print("assets: %d files, %.2f MB, highest sample peak %.2f dBFS, over full scale: %s"
          % (len(peaks), total / 1e6, db(max(peaks)), loud or "none"))


def orders(x, cyc_hz_guess, search=0.04, nmax=40):
    """Level of engine orders (multiples of the cycle frequency) and the tone / between-tone ratio."""
    x = x * np.hanning(len(x))
    n = 1 << 18
    s = np.abs(np.fft.rfft(x, n)) ** 2
    df = SR / n
    fr = np.arange(len(s)) * df
    best = None
    for f in cyc_hz_guess * np.linspace(1 - search, 1 + search, 161):
        k = np.arange(1, nmax + 1)
        v = np.interp(k * f, fr, s).sum()
        if best is None or v > best[0]:
            best = (v, f)
    f = best[1]
    half = max(2 * SR / len(x), f * 0.12)
    out = np.array([s[int((k * f - half) / df):int((k * f + half) / df) + 1].sum() for k in range(1, nmax + 1)])
    top = (nmax + 0.5) * f
    sel = (fr > 0.5 * f) & (fr < min(top, 6000))
    near = np.abs(fr / f - np.round(fr / f)) * f < half
    tone = s[sel & near].mean()
    between = s[sel & ~near].mean()
    return 10 * np.log10(out / out.sum() + 1e-9), 10 * np.log10(tone / between)


def modulation(x):
    """Spectrum of the amplitude envelope, 5..300 Hz (the roughness of an engine)."""
    e = np.abs(x)
    hop = 44
    e = e[:len(e) // hop * hop].reshape(-1, hop).mean(1)
    sr = SR / hop
    e = e / (e.mean() + 1e-12) - 1
    n = 4096
    w = min(2048, len(e))
    seg = [np.abs(np.fft.rfft(e[i:i + w] * np.hanning(w), n)) ** 2 for i in range(0, len(e) - w + 1, w // 2)]
    s = np.mean(seg, axis=0)
    fr = np.fft.rfftfreq(n, 1 / sr)
    edges = 5 * 2 ** (np.arange(0, 19) / 3.0)
    return np.array([np.sqrt(s[(fr >= a) & (fr < b)].sum()) for a, b in zip(edges[:-1], edges[1:])]), float(np.std(e))


def thirds(x):
    x = x.copy()
    lv = M.band_levels(x)[3:26]
    return lv - lv.mean()


def held(x, log, hold):
    """The steady part (after the revs have settled) of one held rev point."""
    i = np.where(log[:, 3] == hold)[0]
    return x[int(log[i[0], 0] * SR) + int(0.5 * SR): int(log[i[-1], 0] * SR)], np.median(log[i[len(i) // 2:], 1])


def engine_compare(old_dir):
    print("\nIn-game engine (steady revs, full load) against the original recording at the same revs")
    print("set   loop rpm  orders-corr  tone/noise game|orig dB  mod-depth game|orig  third-octave diff dB")
    rows = []
    for name, spec in M.SETS.items():
        path = RENDER + name + ".wav"
        if not os.path.exists(path):
            continue
        x = decode(path)
        log = np.loadtxt(RENDER + name + ".csv", delimiter=",")
        level = []
        for h in range(int(log[:, 3].max()) + 1):
            level.append(db(np.sqrt(np.mean(held(x, log, h)[0] ** 2))))
        # a cross-fade midpoint that is much quieter or louder than its neighbours would be phasing
        bump = [level[h] - (level[h - 1] + level[h + 1]) / 2 for h in range(1, len(level) - 1, 2)]
        for i, (rpm, key, _) in enumerate(spec):
            _, cyl, base = M.RECS[key]
            if abs(rpm / base - 1) > 0.03:
                continue        # compare where the game plays the recording's own revs
            game, at = held(x, log, 2 * i)
            src = M.load_rec(M.RECS[key][0] + key + ".mp3")[: len(game)]
            game = game[: len(src)]
            og, hg = orders(game, at / 120.0, 0.03)
            oo, ho = orders(src, base / 120.0)
            strong = oo > -30
            corr = np.corrcoef(og[strong], oo[strong])[0, 1]
            td = np.mean(np.abs(thirds(game) - thirds(src)))
            print("%-5s %6d      %.2f          %5.1f | %5.1f          %.2f | %.2f            %.1f"
                  % (name, rpm, corr, hg, ho, modulation(game)[1], modulation(src)[1], td))
            rows.append((corr, hg - ho, td))
        print("      %-5s cross-fade midpoints vs neighbours: %s dB" % (name, " ".join("%+.1f" % b for b in bump)))
    r = np.array(rows)
    print("median: orders correlation %.2f, tone/noise difference %+.1f dB, spectral shape difference %.1f dB"
          % tuple(np.nanmedian(r, 0)))
    if old_dir and os.path.exists(old_dir + "/eng_on_2.wav"):
        print("\nprevious synthetic engine (same measures, against the V10 recording):")
        for f, rpm in (("eng_on_1", 2500), ("eng_on_2", 4500)):
            y = decode(old_dir + "/" + f + ".wav")[: int(0.44 * SR)]
            key = "v10a_idle" if rpm < 3000 else "v10a_rev"
            _, _, base = M.RECS[key]
            src = M.load_rec(M.CT + key + ".mp3")[: len(y)]
            o1, h1 = orders(y, rpm / 120.0)
            o2, h2 = orders(src, base / 120.0)
            strong = o2 > -30
            print("  %d rpm: orders corr %.2f, tone/noise %.1f | %.1f dB, mod depth %.2f | %.2f, shape diff %.1f dB"
                  % (rpm, np.corrcoef(o1[strong], o2[strong])[0, 1], h1, h2, modulation(y)[1], modulation(src)[1],
                     np.mean(np.abs(thirds(y) - thirds(src)))))


def clicks_and_levels():
    print("\nrecorded game mix")
    for name in list(M.SETS) + ["lap"]:
        path = RENDER + name + ".wav"
        if not os.path.exists(path):
            continue
        x = decode(path, 2).reshape(-1, 2)
        m = x.mean(1)
        d2 = np.abs(np.diff(m, 2))
        # a click = a second difference far above everything in the 40 ms around it
        hop = 441
        blocks = d2[:len(d2) // hop * hop].reshape(-1, hop)
        mx = blocks.max(1)
        ref = np.array([np.median(mx[max(0, i - 4):i + 5]) for i in range(len(mx))])
        sus = np.where((mx > 6 * ref) & (mx > 0.08))[0]
        rms = [np.sqrt(np.mean(m[i:i + SR // 2] ** 2)) for i in range(SR // 2, len(m) - SR, SR // 2)]
        print("  %-5s rms %.1f dBFS (half-second range %.1f..%.1f), peak %.1f, suspected clicks %d%s" % (
            name, db(np.sqrt(np.mean(m ** 2))), db(min(rms)), db(max(rms)), db(np.abs(x).max()), len(sus),
            "" if len(sus) == 0 else " at " + ", ".join("%.2fs" % (i * hop / SR) for i in sus[:8])))


def pictures():
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    names = [n for n in list(M.SETS) + ["lap"] if os.path.exists(RENDER + n + ".wav")]
    fig, ax = plt.subplots(len(names), 1, figsize=(14, 2.4 * len(names)))
    for a, n in zip(ax, names):
        x = decode(RENDER + n + ".wav")
        a.specgram(x + 1e-9, NFFT=4096, Fs=SR, noverlap=3072, vmin=-120, vmax=-30)
        a.set_ylim(0, 5000 if n != "lap" else 9000)
        a.set_title(n)
    plt.tight_layout()
    plt.savefig(RENDER + "spectrograms.png", dpi=80)


if __name__ == "__main__":
    seams()
    engine_compare(sys.argv[1] if len(sys.argv) > 1 else "")
    clicks_and_levels()
    pictures()
