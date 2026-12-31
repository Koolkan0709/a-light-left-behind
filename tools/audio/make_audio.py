"""Generates every sound effect and music loop in res://audio/ from scratch.

All audio in this project is synthesised by this script (sine/noise building
blocks, no samples, no third-party recordings), so it is original work.

Usage (from the project folder, needs Python 3 with numpy and scipy, and
ffmpeg on the PATH for the music):
    python tools/audio/make_audio.py            # everything
    python tools/audio/make_audio.py sfx        # only sound effects
    python tools/audio/make_audio.py music      # only music

Sound effects are written as 16-bit mono WAV to audio/sfx/<hook name>.wav.
Music is written as looping OGG Vorbis to audio/music/<track>.ogg.
The names match the hook names in scripts/audio_manager.gd.
"""
import os
import subprocess
import sys
import wave

import numpy as np
from scipy import signal

SR = 44100
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SFX_DIR = os.path.join(ROOT, "audio", "sfx")
MUSIC_DIR = os.path.join(ROOT, "audio", "music")


# --- Building blocks ----------------------------------------------------------

def rng(seed):
    return np.random.default_rng(seed)


def t(seconds):
    return np.arange(int(SR * seconds)) / SR


def env_exp(seconds, decay, attack=0.004):
    """Fast attack, exponential decay."""
    x = t(seconds)
    e = np.exp(-x / max(decay, 1e-4))
    a = np.clip(x / max(attack, 1e-5), 0.0, 1.0)
    return e * a


def fade(sig, fade_in=0.003, fade_out=0.012):
    n_in = max(int(SR * fade_in), 1)
    n_out = max(int(SR * fade_out), 1)
    out = sig.copy()
    out[:n_in] *= np.linspace(0.0, 1.0, n_in)
    out[-n_out:] *= np.linspace(1.0, 0.0, n_out)
    return out


def sweep(f0, f1, seconds, curve=1.0):
    """Sine whose pitch glides from f0 to f1."""
    x = t(seconds)
    u = (x / seconds) ** curve
    freq = f0 * (f1 / f0) ** u
    phase = 2 * np.pi * np.cumsum(freq) / SR
    return np.sin(phase)


def noise(seconds, seed):
    return rng(seed).uniform(-1.0, 1.0, int(SR * seconds))


def lowpass(sig, hz, order=2):
    sos = signal.butter(order, min(hz, SR * 0.45), btype="low", fs=SR, output="sos")
    return signal.sosfilt(sos, sig)


def highpass(sig, hz, order=2):
    sos = signal.butter(order, hz, btype="high", fs=SR, output="sos")
    return signal.sosfilt(sos, sig)


def bandpass(sig, lo, hi, order=2):
    sos = signal.butter(order, [lo, min(hi, SR * 0.45)], btype="band", fs=SR, output="sos")
    return signal.sosfilt(sos, sig)


def swept_noise(seconds, f0, f1, seed, width=0.6, blocks=24):
    """Noise through a band-pass whose centre glides from f0 to f1 (a whoosh)."""
    src = noise(seconds, seed)
    n = len(src)
    out = np.zeros(n)
    win = signal.windows.hann(2 * (n // blocks) + 2)
    hop = n // blocks
    for i in range(blocks):
        u = i / max(blocks - 1, 1)
        fc = f0 * (f1 / f0) ** u
        band = bandpass(src, fc * (1 - width / 2), fc * (1 + width / 2))
        a = max(i * hop - hop, 0)
        b = min(a + len(win), n)
        out[a:b] += band[a:b] * win[: b - a]
    return out


def partials(freqs, decays, seconds, amps=None):
    """Sum of decaying sines: bells, clangs, glass."""
    x = t(seconds)
    out = np.zeros(len(x))
    amps = amps or [1.0] * len(freqs)
    for f, d, a in zip(freqs, decays, amps):
        out += a * np.sin(2 * np.pi * f * x) * np.exp(-x / d)
    return out


def pad_to(sig, seconds):
    n = int(SR * seconds)
    if len(sig) >= n:
        return sig[:n]
    return np.concatenate([sig, np.zeros(n - len(sig))])


def mix(*layers):
    n = max(len(layer) for layer in layers)
    out = np.zeros(n)
    for layer in layers:
        out[: len(layer)] += layer
    return out


def at(sig, seconds):
    """Delays a layer by the given time."""
    return np.concatenate([np.zeros(int(SR * seconds)), sig])


def drive(sig, amount):
    return np.tanh(sig * amount) / np.tanh(amount)


def finish(sig, peak):
    sig = fade(sig - np.mean(sig))
    top = np.max(np.abs(sig))
    return sig / top * peak if top > 0 else sig


def rattle(seconds, hits, seed, lo=1800.0, hi=5200.0):
    """Short metallic ticks scattered over time: chain links."""
    r = rng(seed)
    out = np.zeros(int(SR * seconds))
    for i in range(hits):
        start = r.uniform(0.0, seconds * 0.85)
        f = r.uniform(lo, hi)
        ping = partials([f, f * 1.48, f * 2.11], [0.018, 0.012, 0.008], 0.07, [1.0, 0.6, 0.4])
        ping *= r.uniform(0.4, 1.0)
        a = int(SR * start)
        b = min(a + len(ping), len(out))
        out[a:b] += ping[: b - a]
    return out


# --- Sound effects ------------------------------------------------------------

def sfx_light_swing():
    return finish(swept_noise(0.16, 1400, 4200, 1) * env_exp(0.16, 0.05, 0.02), 0.55)


def sfx_hit_light():
    body = sweep(190, 85, 0.09) * env_exp(0.09, 0.03)
    snap = lowpass(noise(0.05, 2), 3200) * env_exp(0.05, 0.012)
    return finish(mix(body, snap * 0.8), 0.7)


def sfx_hit_heavy():
    body = sweep(130, 46, 0.22) * env_exp(0.22, 0.07)
    crack = lowpass(noise(0.09, 3), 2200) * env_exp(0.09, 0.02)
    return finish(drive(mix(body * 1.2, crack), 2.2), 0.85)


def sfx_hurt():
    voice = np.sign(sweep(430, 190, 0.24)) * 0.5 + sweep(430, 190, 0.24) * 0.5
    voice = lowpass(voice, 1800) * env_exp(0.24, 0.09)
    grit = bandpass(noise(0.12, 4), 600, 2400) * env_exp(0.12, 0.03)
    return finish(mix(voice, grit * 0.6), 0.7)


def sfx_guard_break():
    clang = partials([523, 811, 1307, 2113, 3170], [0.22, 0.17, 0.12, 0.08, 0.05], 0.5, [1, 0.8, 0.7, 0.5, 0.3])
    crack = highpass(noise(0.08, 5), 1500) * env_exp(0.08, 0.018)
    thud = sweep(150, 60, 0.12) * env_exp(0.12, 0.04)
    return finish(mix(clang, crack * 0.9, thud * 0.8), 0.8)


def sfx_enemy_die():
    fall = sweep(300, 55, 0.4, 0.7) * env_exp(0.4, 0.16)
    dust = highpass(noise(0.45, 6), 900) * env_exp(0.45, 0.14, 0.03)
    return finish(mix(fall, dust * 0.5), 0.7)


def sfx_jump():
    chirp = sweep(290, 520, 0.11) * env_exp(0.11, 0.05, 0.008)
    air = bandpass(noise(0.08, 7), 900, 2600) * env_exp(0.08, 0.025)
    return finish(mix(chirp, air * 0.25), 0.4)


def sfx_dash():
    return finish(swept_noise(0.22, 5200, 900, 8, 0.7) * env_exp(0.22, 0.08, 0.01), 0.6)


def sfx_roll():
    x = t(0.26)
    rumble = lowpass(noise(0.26, 9), 700) * (0.6 + 0.4 * np.sin(2 * np.pi * 14 * x))
    return finish(rumble * env_exp(0.26, 0.11, 0.03), 0.45)


def sfx_checkpoint():
    a = partials([523.25, 1046.5, 1569.8], [0.55, 0.35, 0.2], 1.1, [1.0, 0.4, 0.15])
    b = at(partials([783.99, 1567.98, 2351.9], [0.6, 0.38, 0.2], 0.95, [0.9, 0.35, 0.12]), 0.14)
    return finish(mix(a, b), 0.6)


def sfx_gate_open():
    x = t(0.85)
    grind = lowpass(noise(0.85, 10), 420) * (0.55 + 0.45 * np.sin(2 * np.pi * 9 * x) ** 2)
    hum = np.sin(2 * np.pi * 58 * x) * 0.5
    slide = (grind + hum) * np.clip(x / 0.08, 0, 1) * np.clip((0.85 - x) / 0.2, 0, 1)
    thunk = at(sweep(120, 48, 0.16) * env_exp(0.16, 0.05), 0.72)
    return finish(mix(slide, thunk * 1.3), 0.75)


def sfx_boss_surge():
    x = t(1.5)
    swell = np.clip(x / 1.05, 0, 1) ** 2
    roar = lowpass(noise(1.5, 11), 900) * swell
    sub = sweep(38, 84, 1.05) * np.clip(t(1.05) / 1.05, 0, 1) ** 1.5
    blast = at(drive(sweep(95, 30, 0.45) * env_exp(0.45, 0.16) + lowpass(noise(0.45, 12), 1600) * env_exp(0.45, 0.07), 2.5), 1.05)
    body = mix(roar * 0.7 * np.where(x < 1.05, 1.0, np.exp(-(x - 1.05) / 0.12)), sub * 0.9, blast * 1.4)
    return finish(body, 0.9)


def sfx_blessing_break():
    glass = partials([2093, 2794, 3520, 4698, 6271], [0.2, 0.16, 0.13, 0.09, 0.06], 0.6, [1, 0.8, 0.7, 0.5, 0.35])
    shards = highpass(noise(0.35, 13), 3500) * env_exp(0.35, 0.07)
    tinkle = at(rattle(0.3, 9, 14, 3500, 8000), 0.08)
    return finish(mix(glass, shards * 0.7, tinkle * 0.5), 0.7)


def sfx_ui_click():
    return finish(partials([1040, 2080], [0.012, 0.006], 0.05, [1.0, 0.3]), 0.35)


def sfx_boss_wake():
    x = t(1.3)
    growl = lowpass(signal.sawtooth(2 * np.pi * 52 * x + 0.6 * np.sin(2 * np.pi * 5 * x)), 320)
    growl *= np.clip(x / 0.8, 0, 1) ** 1.6 * np.clip((1.3 - x) / 0.3, 0, 1)
    chains = at(rattle(0.8, 14, 15), 0.25) * 0.35
    return finish(mix(growl, chains), 0.8)


def sfx_boss_tell():
    return finish(partials([660, 990, 1485], [0.07, 0.05, 0.03], 0.2, [1, 0.6, 0.3]), 0.5)


def sfx_boss_leap():
    air = swept_noise(0.36, 500, 2600, 16) * env_exp(0.36, 0.16, 0.03)
    push = sweep(70, 150, 0.2) * env_exp(0.2, 0.07)
    return finish(mix(air, push * 0.9), 0.7)


def sfx_boss_slam():
    boom = sweep(92, 32, 0.55, 0.6) * env_exp(0.55, 0.2)
    crash = lowpass(noise(0.3, 17), 1800) * env_exp(0.3, 0.06)
    return finish(drive(mix(boom * 1.3, crash), 2.6), 0.92)


def sfx_boss_chain():
    throw = swept_noise(0.3, 900, 3200, 18) * env_exp(0.3, 0.12, 0.02)
    links = rattle(0.42, 16, 19)
    return finish(mix(throw * 0.8, links * 0.6), 0.7)


def sfx_boss_sweep():
    n = int(SR * 0.38)
    up = swept_noise(0.19, 380, 1700, 20)
    down = swept_noise(0.19, 1700, 380, 21)
    whoosh = np.concatenate([up, down])[:n] * signal.windows.hann(n)
    return finish(whoosh, 0.7)


def sfx_boss_orb():
    x = t(0.55)
    vib = 1.0 + 0.02 * np.sin(2 * np.pi * 7 * x)
    hum = np.sin(2 * np.pi * 110 * x * vib) + np.sin(2 * np.pi * 116.5 * x * vib) + 0.5 * np.sin(2 * np.pi * 220 * x)
    hiss = bandpass(noise(0.55, 22), 1500, 4000) * 0.15
    return finish((hum + hiss) * signal.windows.hann(len(x)) ** 0.6, 0.6)


def sfx_boss_pillar():
    rise = swept_noise(0.3, 300, 2400, 23) * (t(0.3) / 0.3) ** 2
    burst = at(lowpass(noise(0.22, 24), 2600) * env_exp(0.22, 0.06) + sweep(110, 50, 0.22) * env_exp(0.22, 0.08), 0.28)
    return finish(mix(rise * 0.7, burst * 1.3), 0.78)


def sfx_boss_chain_drop():
    fall = rattle(0.22, 10, 25) * np.linspace(0.4, 1.0, int(SR * 0.22))
    hit = at(mix(sweep(140, 55, 0.2) * env_exp(0.2, 0.06), lowpass(noise(0.12, 26), 2400) * env_exp(0.12, 0.03)), 0.2)
    ring = at(partials([740, 1130, 1890], [0.12, 0.09, 0.05], 0.35, [0.6, 0.5, 0.3]), 0.2)
    return finish(mix(fall * 0.6, hit * 1.2, ring * 0.5), 0.75)


def sfx_boss_exhaust():
    x = t(1.0)
    breath = swept_noise(1.0, 1800, 500, 27, 0.9) * np.clip(x / 0.06, 0, 1) * np.exp(-x / 0.42)
    sag = sweep(130, 62, 0.8) * env_exp(0.8, 0.3, 0.05)
    return finish(mix(breath, sag * 0.5), 0.6)


def sfx_boss_die():
    x = t(2.4)
    rumble = sweep(100, 24, 2.4, 0.8) * np.exp(-x / 1.1)
    crumble = lowpass(noise(2.4, 28), 1200) * np.exp(-x / 0.9) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 3.1 * x)))
    links = rattle(1.6, 30, 29) * 0.3
    fall = at(drive(mix(sweep(80, 28, 0.6) * env_exp(0.6, 0.25), lowpass(noise(0.3, 30), 1400) * env_exp(0.3, 0.08)), 2.2), 1.5)
    return finish(mix(rumble, crumble * 0.6, links, fall * 1.2), 0.9)


def sfx_deflect():
    clang = partials([880, 1320, 1975, 2640, 3960], [0.16, 0.12, 0.09, 0.06, 0.04], 0.4, [1, 0.9, 0.7, 0.5, 0.3])
    tick = highpass(noise(0.03, 31), 2500) * env_exp(0.03, 0.006)
    return finish(mix(clang, tick), 0.7)


SFX = {
    "light_swing": sfx_light_swing, "hit_light": sfx_hit_light, "hit_heavy": sfx_hit_heavy, "hurt": sfx_hurt,
    "guard_break": sfx_guard_break, "enemy_die": sfx_enemy_die, "jump": sfx_jump, "dash": sfx_dash, "roll": sfx_roll,
    "checkpoint": sfx_checkpoint, "gate_open": sfx_gate_open, "boss_surge": sfx_boss_surge,
    "blessing_break": sfx_blessing_break, "ui_click": sfx_ui_click, "boss_wake": sfx_boss_wake,
    "boss_tell": sfx_boss_tell, "boss_leap": sfx_boss_leap, "boss_slam": sfx_boss_slam, "boss_chain": sfx_boss_chain,
    "boss_sweep": sfx_boss_sweep, "boss_orb": sfx_boss_orb, "boss_pillar": sfx_boss_pillar,
    "boss_chain_drop": sfx_boss_chain_drop, "boss_exhaust": sfx_boss_exhaust, "boss_die": sfx_boss_die,
    "deflect": sfx_deflect,
}


def write_wav(path, mono):
    data = np.clip(mono, -1.0, 1.0)
    pcm = (data * 32767.0).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def make_sfx():
    os.makedirs(SFX_DIR, exist_ok=True)
    for name, build in SFX.items():
        sig = build()
        write_wav(os.path.join(SFX_DIR, name + ".wav"), sig)
        print("sfx  %-16s %5.2f s  peak %.2f  rms %.3f" % (name, len(sig) / SR, np.max(np.abs(sig)), np.sqrt(np.mean(sig ** 2))))


# --- Music --------------------------------------------------------------------

NOTE = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}


def hz(name):
    """'A3' -> 220.0"""
    pitch, octave = name[:-1], int(name[-1])
    return 440.0 * 2 ** ((NOTE[pitch] - 9) / 12.0 + (octave - 4))


class Loop:
    """A stereo buffer where anything that runs past the end wraps to the start,
    so the loop point is seamless."""

    def __init__(self, seconds):
        self.n = int(round(SR * seconds))
        self.buf = np.zeros((self.n, 2))

    def add(self, sig, start, pan=0.0, gain=1.0):
        left = gain * np.sqrt(0.5 * (1.0 - pan))
        right = gain * np.sqrt(0.5 * (1.0 + pan))
        idx = (int(round(start * SR)) + np.arange(len(sig))) % self.n
        np.add.at(self.buf[:, 0], idx, sig * left)
        np.add.at(self.buf[:, 1], idx, sig * right)


def tone(freq, seconds, attack, release, harmonics=(1.0,), detune=0.0, seed=0):
    """A soft held note: a few harmonics with slow attack and release."""
    x = t(seconds)
    out = np.zeros(len(x))
    r = rng(seed)
    for h, amp in enumerate(harmonics, 1):
        for d in ((-detune, detune) if detune else (0.0,)):
            out += amp * np.sin(2 * np.pi * freq * h * (1 + d) * x + r.uniform(0, 6.28))
    e = np.clip(x / attack, 0, 1) * np.clip((seconds - x) / release, 0, 1)
    return out * e ** 1.5


def pluck(freq, seconds, decay, harmonics=(1.0, 0.5, 0.25, 0.12)):
    x = t(seconds)
    out = np.zeros(len(x))
    for h, amp in enumerate(harmonics, 1):
        out += amp * np.sin(2 * np.pi * freq * h * x) * np.exp(-x * h / decay)
    return fade(out * np.clip(x / 0.004, 0, 1), 0.002, 0.02)


def drum_low(seconds=0.5, f0=78.0, f1=38.0, decay=0.16):
    return sweep(f0, f1, seconds, 0.5) * env_exp(seconds, decay, 0.003)


def drum_noise(seconds, lo, hi, decay, seed):
    return bandpass(noise(seconds, seed), lo, hi) * env_exp(seconds, decay, 0.002)


def music_title():
    """Slow and lonely: a held minor drone and a few bell notes."""
    bar = 4.0
    loop = Loop(8 * bar)
    chords = [("D2", "A2", "F3"), ("A#1", "F2", "D3"), ("F2", "C3", "A3"), ("C2", "G2", "E3")]
    for i in range(8):
        for j, name in enumerate(chords[i % 4]):
            loop.add(tone(hz(name), bar + 1.6, 1.4, 1.8, (1.0, 0.35, 0.12), 0.0025, i * 7 + j), i * bar, (-0.4, 0.0, 0.4)[j], 0.2)
    bells = [(0.0, "A4"), (1.5, "D5"), (3.0, "F5"), (6.0, "E5"), (8.0, "D5"), (9.5, "F4"), (11.0, "A4"),
             (16.0, "C5"), (17.5, "A4"), (19.0, "F5"), (22.0, "E5"), (24.0, "G4"), (25.5, "C5"), (27.0, "E5"), (29.5, "D5")]
    for k, (when, name) in enumerate(bells):
        loop.add(pluck(hz(name), 3.2, 0.9, (1.0, 0.25, 0.4, 0.08)), when, (-0.5, 0.5)[k % 2], 0.16)
    return loop


def music_exploration():
    """Walking the road: a steady low pulse under a drifting two-note figure."""
    beat = 60.0 / 84.0
    bars = 16
    loop = Loop(bars * 4 * beat)
    roots = ["A1", "A1", "F1", "G1"]
    for b in range(bars):
        root = roots[(b // 2) % 4]
        start = b * 4 * beat
        loop.add(tone(hz(root) * 2, 4 * beat + 0.8, 0.5, 0.9, (1.0, 0.5, 0.2), 0.003, b), start, 0.0, 0.2)
        loop.add(tone(hz(root) * 3, 4 * beat + 0.8, 0.9, 0.9, (1.0, 0.2), 0.004, b + 50), start, 0.3, 0.07)
        for s in (0, 2):
            loop.add(drum_low(0.4, 64, 40, 0.12), start + s * beat, 0.0, 0.22)
    figure = ["E4", "A4", "C5", "B4", "E4", "G4", "C5", "A4", "D4", "F4", "A4", "G4", "D4", "G4", "B4", "A4"]
    for i in range(bars * 2):
        name = figure[i % len(figure)]
        loop.add(pluck(hz(name), 1.6, 0.5), i * 2 * beat + beat * 0.5, (-0.45, 0.45)[i % 2], 0.13)
    return loop


def music_climb():
    """The ascent: a rising arpeggio that keeps pushing upward."""
    beat = 60.0 / 104.0
    bars = 16
    loop = Loop(bars * 4 * beat)
    progression = [("A2", ["A3", "C4", "E4", "A4"]), ("F2", ["F3", "A3", "C4", "F4"]),
                   ("C3", ["G3", "C4", "E4", "G4"]), ("G2", ["G3", "B3", "D4", "G4"])]
    for b in range(bars):
        root, notes = progression[(b // 2) % 4]
        start = b * 4 * beat
        loop.add(tone(hz(root), 4 * beat + 0.5, 0.25, 0.6, (1.0, 0.45, 0.2, 0.1), 0.003, b), start, 0.0, 0.2)
        for s in range(8):
            idx = s % 4 if b % 2 == 0 else (s + 1) % 4
            lift = 2.0 if (s >= 4 and b % 4 == 3) else 1.0
            loop.add(pluck(hz(notes[idx]) * lift, 0.7, 0.28), start + s * beat * 0.5, (-0.5, -0.15, 0.15, 0.5)[s % 4], 0.14)
        for s in range(4):
            loop.add(drum_low(0.3, 70, 42, 0.09), start + s * beat, 0.0, 0.2 if s % 2 == 0 else 0.12)
            loop.add(drum_noise(0.12, 3000, 9000, 0.03, b * 4 + s), start + s * beat + beat * 0.5, 0.2, 0.06)
    return loop


def _boss(bpm, bars, intensity, seed):
    beat = 60.0 / bpm
    loop = Loop(bars * 4 * beat)
    riff = ["D2", "D2", "F2", "D2", "G#2", "G2", "F2", "D#2"]
    for b in range(bars):
        start = b * 4 * beat
        shift = 2 ** (3 / 12.0) if (b % 8) >= 6 else 1.0
        for s in range(8):
            f = hz(riff[s]) * shift
            x = t(beat * 0.5)
            saw = lowpass(signal.sawtooth(2 * np.pi * f * x) + 0.5 * signal.sawtooth(2 * np.pi * f * 2.005 * x), 500 + 500 * intensity)
            loop.add(fade(saw * np.exp(-x / 0.16), 0.003, 0.02), start + s * beat * 0.5, 0.0, 0.17)
        loop.add(tone(hz("D3") * shift, 4 * beat + 0.3, 0.3, 0.4, (1.0, 0.3, 0.3), 0.006, seed + b), start, -0.3, 0.07)
        loop.add(tone(hz("A3") * shift, 4 * beat + 0.3, 0.3, 0.4, (1.0, 0.2), 0.006, seed + b + 99), start, 0.3, 0.05)
        hits = (0, 1.5, 2, 3.5) if intensity < 1.0 else (0, 0.75, 1.5, 2, 2.75, 3.5)
        for s in hits:
            loop.add(drive(drum_low(0.4, 86, 36, 0.14), 1.8), start + s * beat, 0.0, 0.3)
        for s in (1, 3):
            loop.add(drum_noise(0.22, 900, 5000, 0.07, seed + b * 2 + s), start + s * beat, 0.1, 0.16)
        if intensity >= 1.0:
            for s in range(8):
                loop.add(drum_noise(0.06, 5000, 11000, 0.02, seed + 500 + b * 8 + s), start + s * beat * 0.5, -0.2, 0.05)
            if b % 2 == 1:
                for k, name in enumerate(["D5", "C5", "A4", "G#4"]):
                    loop.add(pluck(hz(name) * shift, 0.5, 0.2, (1.0, 0.6, 0.4, 0.3)), start + (2 + k * 0.5) * beat, (-0.4, 0.4)[k % 2], 0.1)
    return loop


def music_boss_phase1():
    """The Guardian: a heavy, halting low riff."""
    return _boss(112.0, 16, 0.6, 100)


def music_boss_phase2():
    """Same riff, faster and harder, with a falling figure on top."""
    return _boss(138.0, 16, 1.0, 200)


MUSIC = {
    "title": music_title, "exploration": music_exploration, "climb": music_climb,
    "boss_phase1": music_boss_phase1, "boss_phase2": music_boss_phase2,
}


def make_music():
    os.makedirs(MUSIC_DIR, exist_ok=True)
    for name, build in MUSIC.items():
        loop = build()
        buf = loop.buf - np.mean(loop.buf, axis=0)
        # Tame the bass so the melody carries on small speakers. The filters run
        # twice round the loop and keep the second pass, so the seam stays clean.
        twice = np.concatenate([buf, buf])
        low = np.stack([lowpass(twice[:, c], 170.0) for c in (0, 1)], axis=1)
        twice = twice - 0.6 * low
        twice = np.stack([highpass(twice[:, c], 38.0) for c in (0, 1)], axis=1)
        buf = twice[loop.n:]
        buf = np.tanh(buf / np.max(np.abs(buf)) * 1.4)
        buf = buf / np.max(np.abs(buf)) * 0.72
        pcm = (buf * 32767.0).astype("<i2")
        tmp = os.path.join(MUSIC_DIR, name + ".tmp.wav")
        with wave.open(tmp, "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        out = os.path.join(MUSIC_DIR, name + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "4", out], check=True)
        os.remove(tmp)
        print("music %-12s %6.2f s  %4d KB" % (name, loop.n / SR, os.path.getsize(out) // 1024))


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    if what in ("all", "sfx"):
        make_sfx()
    if what in ("all", "music"):
        make_music()
