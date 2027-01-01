#!/usr/bin/env python3
"""Synthesizes every sound effect and music loop of the game (numpy + ffmpeg).

All material is original and regenerable:  python3 tools/gen_audio.py
Effects are written as mono WAV to audio/sfx/, music loops as Ogg to audio/music/.
"""

import subprocess
import wave
from pathlib import Path

import numpy as np

SR = 32000
ROOT = Path(__file__).resolve().parent.parent
SFX = ROOT / "audio" / "sfx"
MUSIC = ROOT / "audio" / "music"
rng = np.random.default_rng(7)


# --- building blocks ---------------------------------------------------------

def t_(dur):
    return np.arange(int(SR * dur)) / SR


def env(n, attack=0.002, decay=0.1):
    """Fast linear attack, exponential decay, click-free tail."""
    t = np.arange(n) / SR
    e = np.minimum(t / attack, 1.0) * np.exp(-t / decay)
    tail = min(n, int(SR * 0.004))
    e[-tail:] *= np.linspace(1, 0, tail)
    return e


def sweep(f0, f1, dur, curve=1.0):
    k = np.linspace(0, 1, int(SR * dur)) ** curve
    return np.cumsum(f0 * (f1 / f0) ** k) * 2 * np.pi / SR


def synth(phase, harmonics, rolloff: "float | np.ndarray" = 1.0, odd=False):
    """Band-limited additive oscillator; rolloff may be an array (filter sweep)."""
    out = np.zeros(len(phase))
    for h in range(1, harmonics + 1, 2 if odd else 1):
        out += np.sin(phase * h) / h ** rolloff
    return out


def noise(dur, lo, hi):
    n = int(SR * dur)
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    spec *= 1 / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4)
    x = np.fft.irfft(spec, n)
    return x / np.max(np.abs(x))


def mix(*parts):
    """parts: (start_seconds, signal, gain)."""
    n = max(int(s * SR) + len(x) for s, x, _ in parts)
    out = np.zeros(n)
    for s, x, g in parts:
        i = int(s * SR)
        out[i:i + len(x)] += x * g
    return out


def room(x, wet=0.18, size=0.06):
    """A few dark early reflections so effects do not sound bone dry."""
    taps = [(0.0, x, 1.0)]
    for k, d in enumerate((0.37, 0.61, 1.0)):
        taps.append((size * d, x, wet * 0.7 ** k))
    return mix(*taps)


def write_wav(path, x, peak):
    x = x / max(np.max(np.abs(x)), 1e-9) * peak
    channels = 1 if x.ndim == 1 else x.shape[1]
    with wave.open(str(path), "wb") as w:
        w.setnchannels(channels)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


# --- effects -----------------------------------------------------------------

def blip(f0, f1, dur, decay, harm=7, rolloff=1.3, curve=1.0):
    x = synth(sweep(f0, f1, dur, curve), harm, rolloff, odd=True)
    return x * env(len(x), 0.002, decay)


def click(lo, hi, dur, decay):
    x = noise(dur, lo, hi)
    return x * env(len(x), 0.0005, decay)


def thump(f0, f1, dur, decay):
    x = np.sin(sweep(f0, f1, dur, 0.5))
    return x * env(len(x), 0.002, decay)


def effects():
    out = {}
    # Heard hundreds of times: tiny, soft, alternating two pitches.
    for name, f0, f1 in (("waka_a", 330, 520), ("waka_b", 520, 330)):
        out[name] = (mix((0, blip(f0, f1, 0.06, 0.03, 5, 1.7), 1.0),
                         (0, click(1500, 5000, 0.012, 0.003), 0.15)), 0.22)
    out["ui_hover"] = (click(1800, 4500, 0.03, 0.006), 0.12)
    out["ui_click"] = (mix((0, click(900, 6000, 0.04, 0.008), 0.8),
                           (0, blip(700, 900, 0.05, 0.02), 0.7)), 0.35)

    # Power pellet: low punch, rising buzz and a burst of air.
    rise = synth(sweep(110, 660, 0.55, 1.4), 16, 1.1)
    rise *= env(len(rise), 0.01, 0.3) * (0.75 + 0.25 * np.sin(2 * np.pi * 18 * t_(0.55)))
    out["power"] = (room(mix((0, thump(160, 45, 0.3, 0.12), 1.0), (0, rise, 0.5),
                             (0, click(600, 7000, 0.35, 0.09), 0.35))), 0.75)

    # Ghost eaten: crunch, gulp, then a quick upward zip that climbs per combo.
    for combo in range(1, 5):
        k = 2 ** ((combo - 1) * 3 / 12)
        out[f"ghost_{combo}"] = (room(mix(
            (0, click(300, 3500, 0.09, 0.03), 0.8),
            (0, thump(240 * k, 70, 0.14, 0.06), 1.0),
            (0.08, blip(300 * k, 1500 * k, 0.17, 0.12, 9, 1.4, 1.6), 0.55))), 0.7)

    whoosh = noise(0.4, 400, 3000) * np.sin(np.pi * np.linspace(0, 1, int(SR * 0.4))) ** 2
    out["warp"] = (room(mix((0, whoosh, 0.8), (0, blip(900, 180, 0.35, 0.18, 3, 2.0), 0.35)), 0.35, 0.1), 0.5)
    dash = noise(0.26, 900, 7000)
    dash *= env(len(dash), 0.03, 0.09)
    out["dash"] = (mix((0, dash, 1.0), (0, thump(180, 70, 0.1, 0.04), 0.6)), 0.5)
    turn = noise(0.15, 700, 3500) * np.sin(np.pi * np.linspace(0, 1, int(SR * 0.15))) ** 2
    out["turn180"] = (turn, 0.28)

    out["bonus_spawn"] = (room(mix((0, blip(500, 500, 0.08, 0.04), 1.0),
                                   (0.1, blip(750, 750, 0.12, 0.06), 1.0)), 0.3), 0.4)
    out["bonus_collect"] = (room(mix(
        *[(i * 0.055, blip(f, f * 1.01, 0.11, 0.05), 1.0) for i, f in enumerate((523, 659, 784, 1047))],
        (0, click(3000, 9000, 0.2, 0.06), 0.2)), 0.25), 0.55)

    beat = thump(90, 48, 0.16, 0.05)
    out["heartbeat"] = (mix((0, beat, 1.0), (0.17, beat, 0.65)), 0.45)
    out["power_warn"] = (mix((0, blip(880, 860, 0.07, 0.03), 1.0), (0, click(2000, 6000, 0.02, 0.004), 0.5)), 0.35)

    # Death: caught hit, then a wobbling fall.
    n = int(SR * 0.95)
    wob = 1 + 0.07 * np.sin(2 * np.pi * 11 * np.arange(n) / SR)
    fall = synth(np.cumsum(520 * (70 / 520) ** np.linspace(0, 1, n) * wob) * 2 * np.pi / SR, 9, 1.4)
    fall *= env(n, 0.005, 0.45)
    out["die"] = (room(mix((0, click(200, 4000, 0.18, 0.05), 0.9), (0, thump(150, 40, 0.35, 0.13), 1.0),
                           (0.07, fall, 0.6)), 0.3, 0.09), 0.75)

    # Stage clear: short original brass-style fanfare.
    def brass(midi, dur):
        f = 440 * 2 ** ((midi - 69) / 12)
        t = t_(dur)
        x = sum(synth(2 * np.pi * f * d * t, 12, 1.25) for d in (0.996, 1.004))
        return x * np.minimum(t / 0.012, 1) * np.minimum((dur - t) / 0.05, 1)

    notes = [(0.0, 62, 0.13), (0.14, 62, 0.13), (0.28, 69, 0.22), (0.52, 67, 0.13), (0.66, 71, 0.6)]
    parts = [(s, brass(m, d), 0.5) for s, m, d in notes]
    parts += [(0.66, brass(m, 0.6), 0.3) for m in (62, 67)]
    parts += [(s, thump(150, 50, 0.2, 0.08), 0.9) for s in (0.0, 0.28, 0.66)]
    out["clear"] = (room(mix(*parts), 0.3, 0.11), 0.65)
    return out


# --- music -------------------------------------------------------------------

def hz(midi):
    return 440 * 2 ** ((midi - 69) / 12)


class Loop:
    """A stereo buffer whose note tails wrap to the start, so it loops seamlessly."""

    def __init__(self, bpm, bars, swing=0.0):
        self.step = 60 / bpm / 4
        self.bars = bars
        self.swing = swing
        self.buf = np.zeros((int(SR * self.step * 16 * bars), 2))

    def add(self, bar, step, x, gain, pan=0.0):
        at = (bar * 16 + step + (self.swing if step % 2 else 0)) * self.step
        idx = (np.arange(len(x)) + int(at * SR)) % len(self.buf)
        self.buf[idx, 0] += x * gain * min(1, 1 - pan)
        self.buf[idx, 1] += x * gain * min(1, 1 + pan)


def kick():
    return mix((0, thump(150, 47, 0.28, 0.1), 1.0), (0, click(1000, 5000, 0.01, 0.002), 0.25))


def snare():
    return mix((0, click(1200, 8000, 0.2, 0.05), 0.9), (0, thump(230, 170, 0.1, 0.035), 0.6))


def hat(open_=False):
    return click(6500, 13000, 0.18 if open_ else 0.05, 0.06 if open_ else 0.012)


def bass(midi, dur):
    n = int(SR * dur)
    t = np.arange(n) / SR
    rolloff = 2.4 - 1.4 * np.exp(-t / 0.06)  # plucked filter closing
    x = synth(2 * np.pi * hz(midi) * t, 14, rolloff)
    return x * np.minimum(t / 0.004, 1) * np.minimum((dur - t) / 0.02, 1) * (0.55 + 0.45 * np.exp(-t / 0.15))


def keys(midi, dur, decay=0.18):
    """Electric-piano style FM stab."""
    t = t_(dur)
    f = hz(midi)
    x = np.sin(2 * np.pi * f * t + 1.6 * np.exp(-t / 0.12) * np.sin(2 * np.pi * f * t))
    return x * env(len(x), 0.005, decay)


def pad(midi, dur):
    t = t_(dur)
    x = sum(synth(2 * np.pi * hz(midi) * d * t, 6, 2.0) for d in (0.995, 1.0, 1.006))
    return x * np.minimum(t / 0.5, 1) * np.minimum((dur - t) / 0.5, 1)


def lead(midi, dur):
    t = t_(dur)
    f = hz(midi) * (1 + 0.006 * np.sin(2 * np.pi * 5.5 * t) * np.minimum(t / 0.2, 1))
    x = synth(np.cumsum(f) * 2 * np.pi / SR, 9, 1.6, odd=True)
    return x * np.minimum(t / 0.01, 1) * np.minimum((dur - t) / 0.04, 1)


# D dorian: Dm7, Dm7, G7, G7 / Bbmaj7, A7, Dm7, A7
CHORDS = [(38, (65, 69, 72)), (38, (65, 69, 72)), (43, (65, 71, 74)), (43, (65, 71, 74)),
          (34, (65, 69, 74)), (33, (67, 73, 76)), (38, (65, 69, 72)), (33, (67, 73, 76))]


def menu_music():
    m = Loop(96, 8, swing=0.28)
    for bar, (root, chord) in enumerate(CHORDS):
        for note in chord:
            m.add(bar, 0, pad(note - 12, m.step * 16.5), 0.035, (note % 3 - 1) * 0.5)
            m.add(bar, 6, keys(note, 0.5), 0.09, -0.3)
            m.add(bar, 11, keys(note, 0.4, 0.1), 0.06, 0.3)
        for step, off, length in ((0, 0, 3), (7, 12, 1), (10, 7, 2), (14, 10, 2)):
            m.add(bar, step, bass(root + off, m.step * length), 0.2)
        for step in (0, 10):
            m.add(bar, step, kick(), 0.4)
        for step in (4, 12):
            m.add(bar, step, snare(), 0.13)
        for step in range(0, 16, 2):
            m.add(bar, step, hat(), 0.07 if step % 4 else 0.04, 0.4)
    return m


def game_music(power=False):
    g = Loop(140 if power else 116, 8, swing=0.0 if power else 0.14)
    lift = 2 if power else 0
    # (step, semitones above root, length in steps)
    groove = [(0, 0, 2), (3, 0, 1), (4, 12, 1), (6, 10, 2), (8, 0, 1), (11, 7, 1), (12, 10, 1), (14, 12, 2)]
    hooks = {1: [(8, 74, 2), (11, 72, 1), (12, 69, 3)], 3: [(6, 74, 1), (8, 77, 2), (11, 74, 1), (12, 71, 3)],
             5: [(8, 73, 2), (10, 76, 2), (12, 79, 3)], 7: [(0, 81, 3), (4, 79, 2), (7, 76, 1), (8, 73, 4)]}
    for bar, (root, chord) in enumerate(CHORDS):
        if power:
            for step in range(0, 16, 2):
                g.add(bar, step, bass(root + lift + (12 if step % 4 else 0), g.step * 1.6), 0.2)
            arp = [*chord, chord[0] + 12]
            for step in range(16):
                g.add(bar, step, keys(arp[step % 4] + lift, 0.14, 0.05), 0.08, 0.5 if step % 2 else -0.5)
        else:
            for step, off, length in groove:
                g.add(bar, step, bass(root + off, g.step * length * 0.9), 0.2)
            for step in (2, 7, 10):
                for note in chord:
                    g.add(bar, step, keys(note, 0.2, 0.06), 0.06, -0.35)
            for step, note, length in hooks.get(bar, []):
                g.add(bar, step, lead(note, g.step * length), 0.045, 0.25)
        for step in range(0, 16, 4) if power else (0, 7, 8, 10):
            g.add(bar, step, kick(), 0.42)
        for step in (4, 12):
            g.add(bar, step, snare(), 0.2)
        for step in range(16):
            g.add(bar, step, hat(step % 4 == 2), 0.08 if step % 4 == 2 else 0.035, 0.35)
    return g


def main():
    SFX.mkdir(parents=True, exist_ok=True)
    MUSIC.mkdir(parents=True, exist_ok=True)
    for name, (x, peak) in effects().items():
        write_wav(SFX / f"{name}.wav", x, peak)
    for name, loop in (("menu", menu_music()), ("game", game_music()), ("power", game_music(True))):
        tmp = MUSIC / f"{name}.wav"
        write_wav(tmp, np.tanh(loop.buf * 1.3), 0.8)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(tmp), "-c:a", "libvorbis",
                        "-q:a", "3", str(MUSIC / f"{name}.ogg")], check=True)
        tmp.unlink()


if __name__ == "__main__":
    main()
