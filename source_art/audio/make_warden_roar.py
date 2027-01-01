"""Makes the Warden's roar, growls and grunts out of a man who yells and a demon who growls (see CREDITS.md).
Blender brings numpy and reads the recordings.
Run: blender --background --python make_warden_roar.py -- <folder with the recordings> <wav to write> [roar|growl_1|growl_2|grunt_1|grunt_2|grunt_3]"""
import sys
import wave

import aud
import numpy as np

RATE = 44100
# The warrior: recording, its pitch and the size of the throat (both 1 = as recorded). The monster
# under him: the same and how loud it is. Then how much the voice
# rattles, and how loud all of it is (1 = the roar).
# Too much monster sounds like a dinosaur, a clean and low voice sounds like a moan.
MIXES = {
    # The full roar, only for the start of a phase.
    "roar": (("3yell1.wav", 0.64, 0.9), ("DL DEMON GROWL 1.wav", 0.64, 0.87, 0.38), 0.42, 1.0),
    # Under his breath: when he wakes up, gets angry, pulls at something.
    "growl_1": (("DL DEMON GROWL 2.wav", 0.72, 0.9), ("3yell16.wav", 0.6, 0.88, 0.25), 0.4, 0.55),
    "growl_2": (("DL DEMON GROWL 3.wav", 0.72, 0.9), ("3yell16.wav", 0.56, 0.88, 0.25), 0.4, 0.55),
    # Something hit him.
    "grunt_1": (("3grunt3.wav", 0.62, 0.9), ("DL DEMON FIGHT GRUNT 1.wav", 0.75, 0.9, 0.5), 0.4, 0.75),
    "grunt_2": (("3grunt5.wav", 0.62, 0.9), ("DL DEMON SNARL 3.wav", 0.75, 0.9, 0.4), 0.4, 0.75),
    "grunt_3": (("1yell13.wav", 0.62, 0.9), ("DL DEMON FIGHT GRUNT 1.wav", 0.7, 0.9, 0.4), 0.4, 0.75),
}
# Of the loud part, like the other bosses' roars.
LOUDNESS = 0.2


def read(path, speed):
    sound = aud.Sound(path)
    x = sound.data().mean(1)
    rate = sound.specs[0]
    window = int(0.02 * rate)
    loud = np.sqrt(np.convolve(x * x, np.ones(window) / window, "same"))
    # Starts hard and stops hard: no breath before it and no sigh after it.
    start = np.where(loud > loud.max() * 0.2)[0][0]
    end = np.where(loud > loud.max() * 0.35)[0][-1]
    x = x[max(start - window // 2, 0):end + window]
    y = np.interp(np.arange(0, len(x) - 1, speed * rate / RATE), np.arange(len(x)), x)
    fade = int(0.09 * RATE)
    y[:200] *= np.linspace(0, 1, 200)
    y[-fade:] *= np.linspace(1, 0, fade)
    return y


def level(x):
    """How loud its loud part is."""
    blocks = np.sqrt((x[:len(x) // 2048 * 2048].reshape(-1, 2048) ** 2).mean(1))
    return np.sqrt((blocks[blocks > blocks.max() * 0.3] ** 2).mean())


def band(x, low, high):
    spectrum = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    return np.fft.irfft(spectrum / (1 + (low / np.maximum(f, 1)) ** 4) / (1 + (f / high) ** 4), len(x))


def resize_throat(x, ratio):
    """Moves the resonances of the voice by `ratio` and leaves its pitch alone."""
    size, hop = 2048, 512
    shape = np.hanning(size + 1)[:size]
    padded = np.concatenate([np.zeros(size), x, np.zeros(size * 2)])
    y = np.zeros(len(padded))
    bins = np.arange(size // 2 + 1)
    for start in range(0, len(padded) - size, hop):
        spectrum = np.fft.rfft(padded[start:start + size] * shape)
        cepstrum = np.fft.irfft(np.log(abs(spectrum) + 1e-5))
        # Only its slow part: the throat, without the single tones of the voice.
        cepstrum[90:-89] = 0
        throat = np.fft.rfft(cepstrum).real
        change = np.interp(bins / ratio, bins, throat) - throat
        spectrum *= np.exp(np.clip(change, -3, 3))
        y[start:start + size] += np.fft.irfft(spectrum) * shape / 1.5
    return y[size:size + len(x)]


def rattle(x, amount):
    """The uneven flutter of a voice that is forced: 25 to 75 times a second."""
    noise = band(np.random.default_rng(3).normal(size=len(x)), 25, 75)
    return x * np.clip(1 + amount * noise / noise.std(), 0.1, 2.5)


def convolve(x, h):
    size = 1 << int(np.ceil(np.log2(len(x) + len(h))))
    return np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(h, size), size)[:len(x)]


def main():
    folder, target = sys.argv[sys.argv.index("--") + 1:][:2]
    mix = MIXES[(sys.argv[sys.argv.index("--") + 1:] + ["roar"])[2]]
    (name, pitch, throat), (monster, low, big, loud), rough, volume = mix
    # Slower is deeper, but it also makes the throat bigger: most of that is taken back.
    voice = resize_throat(read(folder + "/" + name, pitch), throat / pitch)
    growl = resize_throat(read(folder + "/" + monster, low), big / low)[:len(voice)]
    end = min(4000, len(growl))
    growl[-end:] *= np.linspace(1, 0, end)
    voice = rattle(voice / level(voice), rough)
    voice[:len(growl)] += growl / level(growl) * loud
    x = np.concatenate([voice / level(voice), np.zeros(int(0.9 * RATE))])
    # A bit of chest.
    x += 0.35 * band(x, 90, 320)
    # Bright, like a voice close to the microphone.
    x += 0.3 * band(x, 1800, 4500)
    x = np.tanh(x * 1.1)
    x = band(x, 75, 9000)
    # The hall answers.
    noise = np.random.default_rng(5)
    t = np.arange(int(1.2 * RATE)) / RATE
    hall = band(noise.normal(size=len(t)) * np.exp(-t / 0.22) * np.minimum(t / 0.02, 1), 150, 2600)
    echo = convolve(x, hall)
    x = x / level(x) + 0.16 * echo / level(echo)
    x = x / level(x) * LOUDNESS * volume
    x = np.tanh(x / 0.9) * 0.9
    fade = int(0.3 * RATE)
    x[-fade:] *= np.linspace(1, 0, fade)
    with wave.open(target, "wb") as file:
        file.setparams((1, 2, RATE, 0, "NONE", ""))
        file.writeframes((x * 32767).astype("<i2").tobytes())


main()
