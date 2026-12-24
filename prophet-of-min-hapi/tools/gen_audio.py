#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Synthesises the soundtrack and effects with a small two-operator FM synth.

Every melody here was composed for this game. Needs numpy and ffmpeg.
Run:  python3 tools/gen_audio.py
"""
import os
import subprocess
import wave

import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
SR = 32000
RNG = np.random.default_rng(7)

NAMES = {"C": 0, "C#": 1, "D": 2, "Eb": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "Bb": 10, "B": 11}


def hz(note):
    name, octave = note[:-1], int(note[-1])
    return 440.0 * 2 ** ((NAMES[name] + 12 * (octave + 1) - 69) / 12)


def fm(freq, dur, ratio=1.0, index=2.0, attack=0.005, decay=0.15, sustain=0.6, release=0.05, idec=8.0, vib=0.0):
    n = int((dur + release) * SR)
    t = np.arange(n) / SR
    env = np.interp(t, [0, attack, attack + decay, dur, dur + release], [0, 1, sustain, sustain * 0.8, 0])
    f = freq * (1 + vib * np.sin(2 * np.pi * 5.5 * t) * np.clip(t * 4 - 0.5, 0, 1))
    phase = 2 * np.pi * np.cumsum(f) / SR
    mod = np.sin(phase * ratio) * index * np.exp(-t * idec * 0.3)
    return np.sin(phase + mod) * env


def noise(dur, decay=30.0, high=False):
    n = int(dur * SR)
    x = RNG.uniform(-1, 1, n)
    if high:
        x = np.diff(x, prepend=0)
    return x * np.exp(-np.arange(n) / SR * decay)


def kick():
    t = np.arange(int(0.18 * SR)) / SR
    return np.sin(2 * np.pi * np.cumsum(45 + 130 * np.exp(-t * 35)) / SR) * np.exp(-t * 18)


def snare():
    t = np.arange(int(0.15 * SR)) / SR
    return noise(0.15, 28) * 0.8 + np.sin(2 * np.pi * 190 * t) * np.exp(-t * 30) * 0.5


INSTR = {
    "bass": dict(ratio=1.0, index=3.2, decay=0.08, sustain=0.55, idec=14),
    "lead": dict(ratio=2.0, index=1.8, decay=0.12, sustain=0.65, vib=0.006, idec=3),
    "brass": dict(ratio=1.0, index=2.6, attack=0.03, decay=0.2, sustain=0.75, idec=2),
    "bell": dict(ratio=3.5, index=2.2, decay=0.5, sustain=0.15, release=0.4, idec=4),
    "pad": dict(ratio=1.0, index=0.9, attack=0.25, decay=0.4, sustain=0.7, release=0.3, idec=1),
    "harp": dict(ratio=2.0, index=1.4, decay=0.25, sustain=0.1, release=0.2, idec=10),
}


def add(buf, start, sig, gain):
    i = int(start * SR)
    n = len(buf)
    # wrap tails around so the loop is seamless
    while len(sig):
        i %= n
        m = min(len(sig), n - i)
        buf[i:i + m] += sig[:m] * gain
        sig = sig[m:]
        i += m


def song(bpm, bars, tracks, drums=None, echo=0.25):
    step = 60.0 / bpm / 4          # sixteenth
    buf = np.zeros(int(bars * 16 * step * SR))
    for inst, gain, seq in tracks:
        pos = 0
        toks = seq.split()
        total = bars * 16
        k = 0
        while pos < total:
            tok = toks[k % len(toks)]
            k += 1
            note, length = tok.split(":")
            length = int(length)
            if note != "-":
                for n in note.split("+"):
                    add(buf, pos * step, fm(hz(n), length * step * 0.92, **INSTR[inst]), gain)
            pos += length
    if drums:
        for s in range(bars * 16):
            c = drums[s % len(drums)]
            if c == "k":
                add(buf, s * step, kick(), 0.55)
            elif c == "s":
                add(buf, s * step, snare(), 0.3)
            elif c == "h":
                add(buf, s * step, noise(0.05, 90, True), 0.12)
    if echo:
        buf = buf + np.roll(buf, int(3 * step * SR)) * echo
    return buf


def write(name, sig, ogg=True, peak=0.85):
    sig = np.tanh(sig / (np.max(np.abs(sig)) + 1e-9) * 1.3)
    sig = sig / np.max(np.abs(sig)) * peak
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((sig * 32767).astype("<i2").tobytes())
    if ogg:
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-c:a", "libvorbis", "-q:a", "3",
                        "-fflags", "+bitexact", "-flags:a", "+bitexact",
                        os.path.join(OUT, name + ".ogg")], check=True)
        os.remove(path)


def music():
    # Title: a slow hymn over a D phrygian-dominant drone
    write("title", song(84, 8, [
        ("pad", 0.22, "D3+A3:16 Eb3+Bb3:16 D3+A3:16 C3+G3:16 G3+D4:16 Eb3+Bb3:16 C3+G3:16 D3+F#3:16"),
        ("brass", 0.3, "D4:6 Eb4:2 F#4:4 A4:4 Bb4:8 A4:4 G4:4 F#4:6 G4:2 A4:8 G4:4 Eb4:4 D4:8 "
                       "Bb4:6 A4:2 G4:4 Bb4:4 D5:8 C5:4 Bb4:4 A4:6 G4:2 F#4:4 Eb4:4 D4:16"),
        ("harp", 0.18, "D5:2 A4:2 F#4:2 A4:2"),
        ("bass", 0.25, "D2:8 D2:8 Eb2:8 Eb2:8 D2:8 D2:8 C2:8 C2:8"),
    ], echo=0.35))
    # Temple / briefing: bells and harp
    write("temple", song(72, 8, [
        ("pad", 0.2, "A2+E3:32 F2+C3:32 G2+D3:32 A2+E3:32"),
        ("harp", 0.25, "A3:2 C4:2 E4:2 A4:2 B4:2 A4:2 E4:2 C4:2 F3:2 A3:2 C4:2 F4:2 G4:2 F4:2 C4:2 A3:2"),
        ("bell", 0.2, "E5:8 -:8 C5:8 D5:4 E5:4 A5:12 -:4 G5:8 E5:8"),
    ], echo=0.4))
    # Act I mission: driving, minor, syncopated
    bass = ("E2:2 E2:2 -:2 E2:2 G2:2 E2:2 A2:2 B2:2 E2:2 E2:2 -:2 E2:2 D3:2 B2:2 A2:2 G2:2 "
            "C2:2 C2:2 -:2 C2:2 E2:2 C2:2 G2:2 E2:2 D2:2 D2:2 -:2 D2:2 F#2:2 A2:2 B2:2 D3:2")
    write("mission", song(132, 16, [
        ("bass", 0.42, bass),
        ("lead", 0.24, "-:16 -:16 -:16 -:16 "
                       "E4:3 G4:3 B4:4 A4:2 G4:2 F#4:2 G4:3 E4:3 D4:6 -:4 "
                       "E4:3 G4:3 C5:4 B4:2 G4:2 E4:2 F#4:3 A4:3 D5:6 B4:4 "
                       "E5:6 D5:2 B4:4 G4:4 A4:3 B4:3 G4:2 F#4:4 E4:4 "
                       "C5:6 B4:2 G4:4 E4:4 F#4:3 G4:3 A4:2 B4:8"),
        ("harp", 0.13, "E4:1 B4:1 -:2 E4:1 G4:1 -:2"),
        ("pad", 0.12, "E3+B3:32 C3+G3:16 D3+A3:16"),
    ], drums="k.h.s.h.k.k.s.hh", echo=0.2))
    # Boss: fast chromatic pressure
    write("boss", song(152, 8, [
        ("bass", 0.45, "D2:2 D2:2 D3:2 D2:2 Eb2:2 D2:2 F2:2 Eb2:2 D2:2 D2:2 D3:2 D2:2 G#2:2 G2:2 F2:2 Eb2:2"),
        ("brass", 0.28, "D4:4 Eb4:4 D4:2 -:2 A4:4 G#4:6 G4:2 F4:4 Eb4:4 "
                        "D5:4 C#5:4 A4:2 -:2 Bb4:4 A4:3 G4:3 F4:2 Eb4:4 D4:4"),
        ("lead", 0.12, "D5:1 A4:1 Eb5:1 A4:1"),
    ], drums="k.hhs.khk.hhs.ss", echo=0.15))
    write("victory", song(120, 4, [
        ("brass", 0.35, "D4:2 F#4:2 A4:2 D5:6 C#5:2 D5:2 E5:8 D5:8 B4:4 C#5:4 D5:16"),
        ("harp", 0.2, "D5:1 A4:1 F#4:1 A4:1"),
        ("bass", 0.3, "D2:8 G2:8 A2:8 D2:8"),
    ], echo=0.3))


def act_two():
    """Act II: a martial Phrygian march and the pursuit theme."""
    write("mars", song(124, 16, [
        ("bass", 0.44, "E2:4 E2:2 F2:2 E2:4 G2:2 F2:2 E2:4 E2:2 F2:2 A2:4 G2:2 F2:2 "
                       "C2:4 C2:2 D2:2 C2:4 E2:2 D2:2 B1:4 B1:2 C2:2 D2:4 F2:4"),
        ("brass", 0.26, "-:32 E4:6 F4:2 G#4:4 F4:4 E4:8 -:8 B4:6 C5:2 B4:4 A4:4 G#4:4 F4:4 E4:8 "
                        "G4:4 C5:4 B4:4 G4:4 A4:6 F4:2 D4:8 F4:4 E4:4 F4:4 G#4:4 E4:16"),
        ("harp", 0.12, "E4:1 F4:1 E4:1 B3:1"),
        ("pad", 0.12, "E3+B3:32 C3+G3:16 B2+F3:16"),
    ], drums="k..ks.k.k.k.s.ss", echo=0.2))
    write("chase", song(164, 8, [
        ("bass", 0.45, "A1:2 A2:2 A1:2 A2:2 G1:2 G2:2 G1:2 G2:2 F1:2 F2:2 F1:2 F2:2 E1:2 E2:2 G#1:2 G#2:2"),
        ("lead", 0.24, "A4:3 C5:3 E5:2 D5:4 B4:4 C5:3 A4:3 F4:2 E4:4 G#4:4 "
                       "A4:3 E5:3 A5:2 G5:4 D5:4 F5:3 E5:3 C5:2 B4:8"),
        ("harp", 0.14, "A4:1 E5:1 C5:1 E5:1"),
    ], drums="k.hks.h.kkh.s.hs", echo=0.15))


def act_three():
    """Act III: a cold, sparse theme in a whole-tone haze."""
    write("void", song(108, 16, [
        ("bass", 0.4, "C2:6 C2:2 F#2:4 E2:4 C2:6 C2:2 Bb1:4 D2:4 G#1:6 G#1:2 D2:4 C2:4 F#1:6 G#1:2 Bb1:4 B1:4"),
        ("bell", 0.2, "-:16 C5:4 E5:4 F#5:8 -:16 Bb4:4 D5:4 E5:8 -:8 G#5:8 F#5:4 E5:4 C5:8 -:8 E5:6 D5:2 B4:8 F#5:16"),
        ("harp", 0.14, "C4:2 D4:2 E4:2 F#4:2 G#4:2 Bb4:2 G#4:2 E4:2"),
        ("pad", 0.16, "C3+F#3:32 Bb2+E3:32 G#2+D3:32 F#2+C3:16 B2+F3:16"),
    ], drums="k...h.s...k.h.s.", echo=0.4))


def act_four():
    """Act IV: a machine ostinato in G minor."""
    write("machine", song(140, 16, [
        ("bass", 0.43, "G1:2 G2:2 G1:1 G1:1 G2:2 Bb1:2 G1:2 D2:2 C#2:2 "
                       "G1:2 G2:2 G1:1 G1:1 G2:2 F2:2 D2:2 C2:2 Bb1:2"),
        ("lead", 0.2, "-:32 G4:2 Bb4:2 D5:4 C#5:2 Bb4:2 G4:4 A4:2 C5:2 Eb5:4 D5:8 "
                      "G5:4 F5:2 D5:2 Bb4:4 C5:4 Eb5:2 D5:2 C5:2 A4:2 G4:8"),
        ("harp", 0.12, "G4:1 D5:1 G5:1 D5:1 Bb4:1 D5:1 G5:1 D5:1"),
        ("pad", 0.13, "G3+D4:32 Eb3+Bb3:32 C3+G3:16 D3+A3:16"),
    ], drums="khkhshkhkhkhshss", echo=0.15))


def act_five():
    """Act V: a broad, urgent anthem in C minor."""
    write("war", song(116, 16, [
        ("bass", 0.42, "C2:4 C2:2 C2:2 G2:4 C2:4 G#1:4 G#1:2 G#1:2 Eb2:4 G#1:4 "
                       "F1:4 F1:2 F1:2 C2:4 F1:4 G1:4 G1:2 G1:2 D2:4 B1:4"),
        ("brass", 0.28, "C4:6 D4:2 Eb4:8 G4:6 F4:2 Eb4:8 F4:6 G4:2 G#4:4 C5:4 B4:8 D5:8 "
                        "C5:6 Bb4:2 G4:8 G#4:6 G4:2 Eb4:8 F4:4 G#4:4 C5:4 Eb5:4 D5:8 B4:8"),
        ("harp", 0.12, "C5:2 G4:2 Eb4:2 G4:2"),
        ("pad", 0.14, "C3+G3:32 G#2+Eb3:32 F2+C3:32 G2+D3:32"),
    ], drums="k.s.k.ss", echo=0.25))


def act_six():
    """Act VI: the title hymn's mode, now moving forward in D."""
    write("finale", song(126, 16, [
        ("bass", 0.42, "D2:2 D2:2 A2:2 D2:2 Eb2:2 D2:2 A2:2 F#2:2 C2:2 C2:2 G2:2 C2:2 Eb2:2 Eb2:2 Bb2:2 G2:2 "
                       "G1:2 G2:2 D2:2 G2:2 Bb1:2 Bb2:2 F2:2 Bb2:2 C2:2 C3:2 G2:2 C3:2 D2:2 D3:2 A2:2 F#2:2"),
        ("brass", 0.28, "D4:4 F#4:4 A4:6 Bb4:2 A4:4 G4:4 F#4:4 Eb4:4 G4:4 C5:4 Bb4:6 A4:2 G4:8 A4:8 "
                        "Bb4:4 D5:4 G5:6 F5:2 D5:8 Bb4:8 C5:4 Eb5:4 G5:8 F#5:8 A5:4 D5:4"),
        ("harp", 0.14, "D5:1 A4:1 F#4:1 A4:1"),
        ("pad", 0.14, "D3+A3:32 C3+G3:16 Eb3+Bb3:16 G2+D3:32 C3+G3:16 D3+F#3:16"),
    ], drums="k.hsk.hsk.hskkss", echo=0.22))


def sweep(f0, f1, dur, index=2.0, ratio=1.0, decay=10.0):
    t = np.arange(int(dur * SR)) / SR
    f = f0 * (f1 / f0) ** (t / dur)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph + index * np.sin(ph * ratio)) * np.exp(-t * decay)


def seq(notes, step, inst):
    buf = np.zeros(int((len(notes) * step + 0.5) * SR))
    for i, n in enumerate(notes):
        add(buf, i * step, fm(hz(n), step * 1.5, **INSTR[inst]), 0.5)
    return buf


def effects():
    w = lambda n, s, p=0.7: write(n, s, ogg=False, peak=p)
    w("shot", sweep(1400, 220, 0.14, 1.5, 2.0, 18), 0.5)
    w("rifle", sweep(900, 90, 0.2, 4.0, 1.5, 14) + noise(0.2, 25) * 0.3, 0.55)
    w("enemy_shot", sweep(500, 140, 0.16, 3.0, 0.5, 14), 0.45)
    w("melee", noise(0.14, 25, True) + sweep(300, 900, 0.14, 0.5, 1, 12) * 0.4, 0.6)
    w("hit", noise(0.09, 40) + sweep(200, 60, 0.09, 2, 1, 20), 0.6)
    w("hurt", sweep(420, 90, 0.3, 5.0, 0.5, 8), 0.7)
    w("boom", noise(0.6, 7) + sweep(120, 30, 0.6, 3, 0.5, 5), 0.8)
    w("door", sweep(110, 70, 0.18, 1.0, 1, 12) + noise(0.18, 30) * 0.25, 0.6)
    w("jump", sweep(220, 520, 0.12, 0.6, 1, 14), 0.35)
    w("empty", sweep(1800, 1500, 0.05, 0.2, 1, 60), 0.4)
    w("pickup", seq(["E5", "A5", "C#6"], 0.06, "bell"), 0.5)
    w("rescue", seq(["A4", "C#5", "E5", "A5"], 0.09, "harp"), 0.6)
    w("terminal", seq(["D5", "A5", "D6"], 0.1, "bell"), 0.6)
    w("special", seq(["D4", "F#4", "A4", "Bb4", "D5", "F#5", "A5"], 0.07, "brass"), 0.7)
    w("shield", sweep(600, 620, 0.2, 2.0, 1.41, 10), 0.4)
    w("blip", sweep(880, 880, 0.04, 0.3, 1, 30), 0.3)
    w("select", seq(["A4", "E5"], 0.05, "harp"), 0.5)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    music()
    effects()
    act_two()
    act_three()
    act_four()
    act_five()
    act_six()
    print("audio written to", os.path.normpath(OUT))
