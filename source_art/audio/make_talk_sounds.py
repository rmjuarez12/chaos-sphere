"""Makes the syllables that the characters talk with in dialogues: a, e, i, o and u for each.
Run: python make_talk_sounds.py <folder assets/audio>"""
import os
import random
import struct
import sys
import wave
from math import cos, exp, pi, sin, tanh

RATE = 44100
# The three loudest overtones of each vowel, in Hz, for a grown-up.
VOWELS = {"a": (800, 1250, 2600), "e": (480, 1900, 2600), "i": (300, 2300, 3000), "o": (480, 880, 2500), "u": (330, 800, 2400)}
# pitch: Hz. size: smaller heads have higher overtones. length: seconds. buzz: like a robot,
# 0 to 1, at its rate in Hz. drive: distortion. echo: hollow, 0 to 1. glide: how the pitch goes.
VOICES = {
    "bolt": dict(pitch=270, size=1.22, length=0.085, buzz=0.35, buzz_rate=135, drive=1.3, echo=0.0, glide=1.06),
    "pip": dict(pitch=455, size=1.42, length=0.075, buzz=0.0, buzz_rate=0, drive=1.0, echo=0.0, glide=1.12),
    "warden": dict(pitch=92, size=0.84, length=0.13, buzz=0.3, buzz_rate=46, drive=2.6, echo=0.25, glide=0.9),
    "mystery": dict(pitch=150, size=0.95, length=0.13, buzz=0.45, buzz_rate=23, drive=1.5, echo=0.5, glide=0.94),
}
LOUDNESS = 0.16


def resonate(signal, frequency, width):
    r = exp(-pi * width / RATE)
    a, b = 2 * r * cos(2 * pi * frequency / RATE), -r * r
    y1 = y2 = 0.0
    out = []
    for x in signal:
        y = x * (1 - r) + a * y1 + b * y2
        out.append(y)
        y1, y2 = y, y1
    return out


def syllable(vowel, pitch, size, length, buzz, buzz_rate, drive, echo, glide):
    noise = random.Random(vowel)
    count = int(length * RATE)
    phase, source = 0.0, []
    for i in range(count):
        phase = (phase + pitch * glide ** (i / count) / RATE) % 1.0
        # A soft sawtooth, with a little breath.
        source.append((1 - 2 * phase) * min(1.0, phase * 12) + noise.uniform(-0.04, 0.04))
    mixed = [0.0] * count
    for loud, frequency in zip((1.0, 0.7, 0.3), VOWELS[vowel]):
        for i, value in enumerate(resonate(source, frequency * size, 90 * size)):
            mixed[i] += value * loud
    peak = max(abs(value) for value in mixed)
    out = []
    for i, value in enumerate(mixed):
        t = i / count
        shape = min(1.0, t * 12) * min(1.0, (1 - t) * 2.5) ** 1.5
        value = tanh(value / peak * drive) * (1 - buzz * (0.5 + 0.5 * sin(2 * pi * buzz_rate * i / RATE)))
        out.append(value * shape)
    if echo:
        gap = int(0.045 * RATE)
        out += [0.0] * (gap * 3)
        for i in range(gap, len(out)):
            out[i] += out[i - gap] * echo
    return out


def save(path, samples):
    loud = (sum(value * value for value in samples) / len(samples)) ** 0.5
    gain = min(LOUDNESS / loud, 0.95 / max(abs(value) for value in samples))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as file:
        file.setparams((1, 2, RATE, 0, "NONE", ""))
        file.writeframes(b"".join(struct.pack("<h", int(value * gain * 32767)) for value in samples))


def main():
    folder = sys.argv[1]
    for who, voice in VOICES.items():
        for vowel in VOWELS:
            save(f"{folder}/voices/{who}/talk_{vowel}.wav", syllable(vowel, **voice))
    # Nobody in particular: a soft tick.
    count = int(0.03 * RATE)
    save(f"{folder}/text_tick.wav", [sin(2 * pi * 1150 * i / RATE) * exp(-i / count * 6) * min(1, i / 60) for i in range(count)])


main()
