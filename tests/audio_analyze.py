#!/usr/bin/env python3
"""Numeric and visual checks of assets/audio.  python3 tests/audio_analyze.py [plot_dir]"""
import glob
import os
import subprocess
import sys

import numpy as np
from scipy.signal import lfilter

SR = 44100
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
LOOPS = ("eng_", "skid", "wind", "nitro.", "scrape", "turbo", "rain", "music_")


def load(p):
    ch = int(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "stream=channels", "-of", "csv=p=0", p]))
    raw = subprocess.check_output(["ffmpeg", "-v", "error", "-i", p, "-f", "f32le", "-"])
    return np.frombuffer(raw, "<f4").reshape(-1, ch).astype(float)


def biquad(kind, f0, q, g=0.0):
    k = np.tan(np.pi * f0 / SR)
    if kind == "shelf":
        vh = 10 ** (g / 20)
        vb = vh ** 0.4996667741545416
        a0 = 1 + k / q + k * k
        return ([(vh + vb * k / q + k * k) / a0, 2 * (k * k - vh) / a0, (vh - vb * k / q + k * k) / a0],
                [1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0])
    a0 = 1 + k / q + k * k
    return [1, -2, 1], [1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0]


def loudness(x):
    """BS.1770 integrated loudness with gating (short files: one block)."""
    y = x
    for b, a in (biquad("shelf", 1681.97, 0.7071752, 3.99984), biquad("hp", 38.135, 0.5003270)):
        y = lfilter(b, a, y, axis=0)
    n, hop = int(0.4 * SR), int(0.1 * SR)
    if len(y) < n:
        z = np.array([np.sum(np.mean(y ** 2, 0))])
    else:
        z = np.array([np.sum(np.mean(y[i:i + n] ** 2, 0)) for i in range(0, len(y) - n + 1, hop)])
    l = -0.691 + 10 * np.log10(z + 1e-12)
    z = z[l > -70]
    rel = -0.691 + 10 * np.log10(z.mean()) - 10
    z = z[-0.691 + 10 * np.log10(z) > rel]
    return -0.691 + 10 * np.log10(z.mean())


def centroid(m):
    s = np.abs(np.fft.rfft(m)) ** 2
    f = np.fft.rfftfreq(len(m), 1 / SR)
    return float((s * f).sum() / s.sum())


def tempo(m):
    hop, n = 256, 1024
    fr = np.lib.stride_tricks.sliding_window_view(m, n)[::hop] * np.hanning(n)
    mag = np.log1p(10 * np.abs(np.fft.rfft(fr, axis=1)))
    on = np.maximum(np.diff(mag, axis=0), 0).sum(1)
    on -= on.mean()
    ac = np.fft.irfft(np.abs(np.fft.rfft(on, 2 * len(on))) ** 2)
    fps = SR / hop
    lags = np.arange(int(fps * 60 / 180), int(fps * 60 / 80))
    # sum the first four multiples for a fine estimate
    score = lambda bpm: sum(np.interp(fps * 60 / bpm * k, np.arange(len(ac)), ac) for k in (1, 2, 4, 8))
    bpms = np.arange(80, 180, 0.1)
    return float(bpms[np.argmax([score(b) for b in bpms])])


def main():
    bad = []
    total = 0
    cents = {}
    print("%-18s %6s %5s %7s %7s %7s %8s %7s %6s" % ("file", "KB", "sec", "peak", "rms", "LUFS", "DC", "seam", "centr"))
    for p in sorted(glob.glob(ROOT + "/*.wav") + glob.glob(ROOT + "/*.ogg")):
        name = os.path.basename(p)
        x = load(p)
        m = x.mean(1)
        total += os.path.getsize(p)
        pk = 20 * np.log10(np.abs(x).max() + 1e-12)
        dc = float(np.abs(x.mean(0)).max())
        seam = ""
        if name.startswith(LOOPS):
            # jump across the seam compared with the 99.9th percentile of normal sample steps
            step = np.percentile(np.abs(np.diff(x, axis=0)), 99.9)
            ratio = float(np.abs(x[0] - x[-1]).max() / step)
            seam = "%.2f" % ratio
            if ratio > 1.2:
                bad.append(name + " seam")
        elif np.abs(x[0]).max() > 0.02 or np.abs(x[-1]).max() > 0.02:
            bad.append(name + " does not start/end at zero")
        c = centroid(m)
        cents[name] = c
        print("%-18s %6.0f %5.2f %7.2f %7.2f %7.2f %8.5f %7s %6.0f" % (
            name, os.path.getsize(p) / 1024, len(x) / SR, pk, 20 * np.log10(np.sqrt((x ** 2).mean())),
            loudness(x), dc, seam, c))
        if pk > -1.0:
            bad.append(name + " peak")
        if dc > 0.003:
            bad.append(name + " DC")
        if name.startswith("music_"):
            print("   tempo %.1f BPM, frames %d" % (tempo(m), len(x)))
    for layer in ("on", "off"):
        seq = [cents["eng_%s_%d.wav" % (layer, i)] for i in range(5)]
        print("centroid", layer, [int(v) for v in seq])
        if any(b <= a for a, b in zip(seq, seq[1:])):
            bad.append("centroid not rising " + layer)
    print("total MB %.2f" % (total / 1e6))
    print("PROBLEMS:", bad or "none")
    if len(sys.argv) > 1:
        plots(sys.argv[1])


def plots(out):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    os.makedirs(out, exist_ok=True)

    def grid(fname, names, cols, fmax, nfft):
        rows = (len(names) + cols - 1) // cols
        fig, ax = plt.subplots(rows, cols, figsize=(3.2 * cols, 2.3 * rows), squeeze=False)
        for a in ax.flat:
            a.axis("off")
        for a, nm in zip(ax.flat, names):
            m = load(os.path.join(ROOT, nm)).mean(1)
            a.axis("on")
            a.specgram(m + 1e-9, NFFT=nfft, Fs=SR, noverlap=nfft // 2, vmin=-110, vmax=-25, cmap="magma")
            a.set_ylim(0, fmax)
            a.set_title(nm, fontsize=8)
            a.tick_params(labelsize=6)
        fig.tight_layout()
        fig.savefig(os.path.join(out, fname), dpi=90)
        plt.close(fig)

    grid("engine.png", ["eng_%s_%d.wav" % (l, i) for l in ("on", "off") for i in range(5)], 5, 6000, 4096)
    names = sorted(os.path.basename(p) for p in glob.glob(ROOT + "/*.wav") if "eng_" not in p)
    grid("fx.png", names, 5, 12000, 512)
    grid("music.png", ["music_race.ogg", "music_menu.ogg"], 1, 12000, 2048)


if __name__ == "__main__":
    main()
