"""Makes the sounds of Bolt's lightning: his dash, and its clash with the Warden's.
Run: python make_lightning_sounds.py <folder assets/audio>"""
import os
import random
import struct
import sys
import wave
from math import exp, pi, sin, tanh

RATE = 44100


def crackle(noise, count, rate, decay):
    """Single sharp snaps, closer together at first."""
    out = [0.0] * count
    at = 0.0
    while at < count:
        start = int(at)
        loud = noise.uniform(0.3, 1.0) * exp(-start / RATE / decay)
        for i in range(start, min(count, start + 160)):
            out[i] += loud * noise.uniform(-1, 1) * exp(-(i - start) / 30)
        at += noise.expovariate(rate * exp(-start / RATE / decay) + 12) * RATE
    return out


def smooth(signal, share):
    """A low pass; `share` per sample, a number or a function of the time."""
    y, out = 0.0, []
    for i, x in enumerate(signal):
        y += (x - y) * (share(i / RATE) if callable(share) else share)
        out.append(y)
    return out


def zap(length, start, end, fall, seed):
    """A buzz that drops, ring-modulated like a spark."""
    noise = random.Random(seed)
    phase, out = 0.0, []
    for i in range(int(length * RATE)):
        t = i / RATE
        pitch = end + (start - end) * exp(-t / fall)
        phase += pitch * (1 + 0.12 * noise.uniform(-1, 1)) / RATE
        saw = 2 * (phase % 1.0) - 1
        out.append(saw * (0.6 + 0.4 * sin(2 * pi * 97 * t)))
    return out


def dash():
    noise = random.Random(3)
    count = int(0.55 * RATE)
    hiss = smooth([noise.uniform(-1, 1) for _ in range(count)], lambda t: 0.12 + 0.6 * exp(-t / 0.07))
    buzz = zap(0.55, 2100, 130, 0.055, 4)
    snaps = crackle(noise, count, 190, 0.16)
    out = []
    for i in range(count):
        t = i / RATE
        shape = min(1.0, t / 0.002)
        out.append(shape * (1.0 * hiss[i] * exp(-t / 0.11) + 0.5 * buzz[i] * exp(-t / 0.12) + 1.1 * snaps[i]
                            + 0.8 * sin(2 * pi * (70 * t + 4.0 * (1 - exp(-t / 0.03)))) * exp(-t / 0.1)))
    return out


def clash():
    noise = random.Random(8)
    count = int(1.5 * RATE)
    boom = smooth(smooth([noise.uniform(-1, 1) for _ in range(count)], lambda t: 0.015 + 0.5 * exp(-t / 0.05)), 0.2)
    buzz = zap(1.5, 2600, 70, 0.09, 9)
    snaps = crackle(noise, count, 240, 0.4)
    ring = [(523, 0.35), (831, 0.28), (1318, 0.2), (2093, 0.13)]
    out = []
    for i in range(count):
        t = i / RATE
        value = 3.2 * boom[i] * exp(-t / 0.32) + 0.55 * buzz[i] * exp(-t / 0.2) + 1.0 * snaps[i]
        value += 1.2 * sin(2 * pi * (46 * t + 5.0 * (1 - exp(-t / 0.05)))) * exp(-t / 0.3)
        value += 0.22 * sum(sin(2 * pi * f * 1.01 * t) * exp(-t / d) for f, d in ring)
        out.append(min(1.0, t / 0.001) * value)
    return out


def write(path, signal, loudness):
    mean = (sum(x * x for x in signal[:RATE // 3]) / (RATE // 3)) ** 0.5
    fade = int(0.06 * RATE)
    with wave.open(path, "wb") as file:
        file.setparams((1, 2, RATE, 0, "NONE", ""))
        data = bytearray()
        for i, x in enumerate(signal):
            x = tanh(x / mean * loudness) * min(1.0, (len(signal) - i) / fade) * 0.95
            data += struct.pack("<h", int(x * 32767))
        file.writeframes(bytes(data))


folder = sys.argv[1]
write(os.path.join(folder, "lightning_dash.wav"), dash(), 0.24)
write(os.path.join(folder, "lightning_clash.wav"), clash(), 0.34)
