"""Building blocks of tools/assets/make_sounds.py: noise, notes, voices, rooms, loudness and WAV files. Only numpy.

Everything is made of random numbers with fixed seeds, so the same code always writes the same files. A loop is made in a
circle: noise comes from a spectrum (which repeats without a seam) and whatever sounds past the end goes on at the start.
"""
import struct
import zlib

import numpy as np

TAU = 2.0 * np.pi


def rng_for(name):
    return np.random.default_rng(zlib.crc32(name.encode()))


def midi(note):
    return 440.0 * 2.0 ** ((note - 69) / 12.0)


def times(seconds, sr):
    return np.arange(int(round(seconds * sr))) / sr


def smooth(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


# --- Envelopes ----------------------------------------------------------------

def hit(t, attack, decay):
    """Rises softly and dies away; `decay` is the time to a third."""
    return smooth(0.0, attack, t) * np.exp(-np.maximum(t - attack, 0.0) / decay)


def swell(t, length, attack, release):
    return smooth(0.0, attack, t) * smooth(length, length - release, t)


def curve(t, points):
    """A line through [(second, value), ...] with soft corners."""
    x = np.array([p[0] for p in points], float)
    y = np.array([p[1] for p in points], float)
    i = np.clip(np.searchsorted(x, t, side="right") - 1, 0, len(x) - 2)
    u = np.clip((t - x[i]) / np.maximum(x[i + 1] - x[i], 1e-6), 0.0, 1.0)
    return y[i] + (y[i + 1] - y[i]) * u * u * (3.0 - 2.0 * u)


# --- Noise ---------------------------------------------------------------------

def bell(f, middle, width):
    """How much of each frequency passes: 1 at the middle, falling over `width` octaves to both sides."""
    return np.exp(-0.5 * (np.log2(np.maximum(f, 1.0) / middle) / width) ** 2)


def band(n, sr, rng, middle, width, tilt=0.0):
    """Noise around a frequency; it repeats after n samples without a seam. `tilt`: dB per octave."""
    f = np.fft.rfftfreq(n, 1.0 / sr)
    gain = bell(f, middle, width) * (np.maximum(f, 20.0) / middle) ** (tilt / 6.02)
    gain[0] = 0.0
    spectrum = (rng.standard_normal(len(f)) + 1j * rng.standard_normal(len(f))) * gain
    x = np.fft.irfft(spectrum, n)
    return x / (np.sqrt(np.mean(x * x)) + 1e-12)


def moving(n, sr, rng, middle, width, loop=False, size=512):
    """Noise whose middle frequency (function of the second, or a number) and width move."""
    hop = size // 2
    window = 0.5 - 0.5 * np.cos(TAU * np.arange(size) / size)
    f = np.fft.rfftfreq(size, 1.0 / sr)
    count = int(np.ceil(n / hop)) if loop else int(np.ceil(n / hop)) + 1
    out = np.zeros(n + size * 2)
    for i in range(count):
        t = i * hop / sr
        m = middle(t) if callable(middle) else middle
        w = width(t) if callable(width) else width
        gain = bell(f, m, w)
        gain[0] = 0.0
        frame = np.fft.irfft((rng.standard_normal(len(f)) + 1j * rng.standard_normal(len(f))) * gain, size)
        frame /= np.sqrt(np.sum(gain ** 2) + 1e-9)
        out[i * hop:i * hop + size] += frame * window
    x = out[:n].copy()
    if loop:
        rest = out[n:n + size]
        x[:len(rest)] += rest
    return x / (np.sqrt(np.mean(x * x)) + 1e-12)


def wander(n, rng, steps, low, high):
    """A slow line between two values that ends where it begins; `steps` turns in the loop."""
    t = np.arange(n) / n
    x = np.zeros(n)
    for k in range(1, steps + 1):
        x += np.cos(TAU * (k * t + rng.random())) * (0.4 + 0.6 * rng.random()) / k ** 0.5
    x = (x - x.min()) / (x.max() - x.min() + 1e-9)
    return low + (high - low) * x


def filtered(x, sr, gain, loop=False):
    """Passes x through gain(frequencies)."""
    n = len(x)
    m = n if loop else n + 4096
    f = np.fft.rfftfreq(m, 1.0 / sr)
    shape = gain(f)
    if x.ndim == 2:
        shape = shape[:, None]
    return np.fft.irfft(np.fft.rfft(x, m, axis=0) * shape, m, axis=0)[:n]


def low_pass(cut, steep=4):
    return lambda f: 1.0 / np.sqrt(1.0 + (f / cut) ** (2 * steep))


def high_pass(cut, steep=3):
    return lambda f: 1.0 / np.sqrt(1.0 + (cut / np.maximum(f, 0.01)) ** (2 * steep))


# --- Notes: seconds, frequency and strength in, sound out ------------------------

def ending(t):
    """Brings the last third of a note down to nothing, so that it does not stop short."""
    return smooth(t[-1], t[-1] * 0.66, t)


def modes(seconds, sr, parts, attack=0.003):
    """Struck things: [(frequency, strength, decay), ...]."""
    t = times(seconds, sr)
    x = np.zeros(len(t))
    for i, (f, a, d) in enumerate(parts):
        if f < sr * 0.45:
            x += a * np.sin(TAU * f * t + i * 1.7) * np.exp(-t / d)
    return x * smooth(0.0, attack, t) * ending(t)


def mallet(f, sr, power=1.0, soft=0.5, long=1.0):
    """A wooden bar with a metal glow, struck with felt."""
    d = 0.55 * (300.0 / f) ** 0.45 * long
    seconds = min(d * 6.0, 4.5)
    t = times(seconds, sr)
    x = np.sin(TAU * f * t) * np.exp(-t / d)
    x += 0.16 * np.sin(TAU * f * 2.0 * t + 0.4) * np.exp(-t / (d * 0.55))
    x += (0.24 - 0.16 * soft) * np.sin(TAU * f * 3.93 * t + 1.0) * np.exp(-t / (d * 0.18)) * (f * 3.93 < sr * 0.45)
    x += 0.05 * (1.0 - soft) * np.sin(TAU * f * 9.2 * t) * np.exp(-t / (d * 0.05)) * (f * 9.2 < sr * 0.45)
    x *= 1.0 + 0.10 * np.sin(TAU * 4.6 * t) * smooth(0.1, 0.5, t) # the glow breathes
    return power * x * smooth(0.0, 0.004 + 0.010 * soft, t) * ending(t)


def pluck(f, sr, power=1.0, bright=0.5, long=1.0):
    """A harp or thumb piano: high parts fade first."""
    d = 0.75 * (260.0 / f) ** 0.5 * long
    seconds = min(d * 5.5, 5.0)
    t = times(seconds, sr)
    x = np.zeros(len(t))
    for k in range(1, 11):
        if f * k > sr * 0.42:
            break
        stretch = f * k * np.sqrt(1.0 + 0.00025 * k * k)
        x += np.sin(TAU * stretch * t + 0.5 * k) * np.exp(-t * (0.55 + 0.45 * k ** 1.15) / d) / k ** (2.3 - bright) * np.sin(np.pi * k * 0.29)
    return power * x * smooth(0.0, 0.005, t) * ending(t)


def glass(f, sr, power=1.0, long=1.0, attack=0.012):
    """A crystal: clear, with a few parts that are not in tune with it."""
    d = 0.9 * (700.0 / f) ** 0.4 * long
    seconds = min(d * 5.0, 5.0)
    t = times(seconds, sr)
    x = np.zeros(len(t))
    for ratio, a, short in [(1.0, 1.0, 1.0), (1.003, 0.5, 1.0), (2.76, 0.14, 0.45), (5.4, 0.035, 0.2)]:
        if f * ratio < sr * 0.42:
            x += a * np.sin(TAU * f * ratio * t) * np.exp(-t / (d * short))
    return power * x * smooth(0.0, attack, t) * ending(t)


def pad(f, sr, seconds, rng, attack=1.6, release=2.4, bright=900.0, voices=5, tilt=1.35):
    """A soft chord voice in stereo: several strings that are slightly out of tune with each other."""
    t = times(seconds, sr)
    out = np.zeros((len(t), 2))
    for v in range(voices):
        off = (v - (voices - 1) / 2.0) / max(voices - 1, 1)
        g = f * 2.0 ** (off * 13.0 / 1200.0)
        x = np.zeros(len(t))
        slow = 1.0 + 0.25 * np.sin(TAU * (0.07 + 0.05 * rng.random()) * t + rng.random() * TAU)
        phase = TAU * g * t + 0.10 * np.sin(TAU * (0.2 + 0.2 * rng.random()) * t + rng.random() * TAU)
        for k in range(1, 13):
            if g * k > sr * 0.42:
                break
            dark = 1.0 / np.sqrt(1.0 + (g * k / (bright * slow)) ** 4)
            x += np.sin(k * phase + rng.random() * TAU) / k ** tilt * dark
        turn = 0.5 + 0.38 * off * (1 if v % 2 else -1) * 2.0
        out[:, 0] += x * np.cos(turn * np.pi / 2)
        out[:, 1] += x * np.sin(turn * np.pi / 2)
    return out * swell(t, seconds, attack, release)[:, None] / voices


def flute(f, sr, seconds, rng, power=1.0, breath=0.10, attack=0.12):
    """An airy pipe, for calls from far away."""
    t = times(seconds, sr)
    shake = 1.0 + 0.006 * np.sin(TAU * 4.7 * t) * smooth(0.25, 0.8, t)
    phase = TAU * np.cumsum(f * shake * (1.0 - 0.03 * np.exp(-t / 0.05))) / sr
    x = np.sin(phase) + 0.20 * np.sin(2 * phase + 0.4) + 0.07 * np.sin(3 * phase + 1.0)
    x += breath * band(len(t), sr, rng, f * 1.6, 0.6)
    return power * x * swell(t, seconds, attack, min(0.45, seconds * 0.45))


def choir(f, sr, seconds, rng, vowel=((520, 90, 1.0), (980, 130, 0.45), (2500, 260, 0.12)), attack=1.2, release=2.0):
    """Voices that hold one note, in stereo."""
    t = times(seconds, sr)
    out = np.zeros((len(t), 2))
    for v in range(5):
        shake = 1.0 + 0.004 * np.sin(TAU * (4.4 + rng.random()) * t + rng.random() * TAU) + (v - 2) * 0.0016
        phase = TAU * np.cumsum(f * shake) / sr
        x = np.zeros(len(t))
        for k in range(1, 26):
            g = f * k
            if g > sr * 0.42:
                break
            open_ = sum(a / (1.0 + ((g - m) / w) ** 2) for m, w, a in vowel) + 0.03
            x += np.sin(k * phase + rng.random() * TAU) * open_ / k ** 0.75
        turn = 0.15 + 0.175 * v
        out[:, 0] += x * np.cos(turn * np.pi / 2)
        out[:, 1] += x * np.sin(turn * np.pi / 2)
    return out * swell(t, seconds, attack, release)[:, None] / 5.0


def drum(f, sr, power=1.0, decay=0.45, skin=0.25, rng=None):
    """A large soft drum: the pitch falls a little."""
    t = times(decay * 5.0, sr)
    phase = TAU * np.cumsum(f * (1.0 + 0.55 * np.exp(-t / 0.035))) / sr
    x = np.sin(phase) * hit(t, 0.004, decay) + 0.35 * np.sin(1.59 * phase) * hit(t, 0.004, decay * 0.45)
    if rng is not None:
        x += skin * band(len(t), sr, rng, 420.0, 0.9) * hit(t, 0.003, 0.035)
    return power * x * ending(t)


def drop(f, sr, power=1.0, length=0.05, rise=0.5):
    """A drop or bubble: a tiny tone that slides up."""
    t = times(length * 4.0, sr)
    phase = TAU * np.cumsum(f * (1.0 + rise * smooth(0.0, length * 2.5, t))) / sr
    return power * np.sin(phase) * hit(t, min(0.003, length * 0.2), length)


# --- Putting things together ------------------------------------------------------

def put(out, x, at, sr, pan=0.5, loop=False):
    """Adds x to `out` from second `at` on. In a loop the end goes on at the start."""
    n = len(out)
    i = int(round(at * sr))
    if out.ndim == 2 and x.ndim == 1:
        x = np.stack([x * np.cos(pan * np.pi / 2), x * np.sin(pan * np.pi / 2)], axis=1) * 1.2
    if loop:
        i %= n
        while len(x):
            part = min(len(x), n - i)
            out[i:i + part] += x[:part]
            x = x[part:]
            i = 0
    elif i < n:
        part = min(len(x), n - i)
        out[i:i + part] += x[:part]


def room(x, sr, seconds, wet, rng, dark=2800.0, wait=0.018, loop=False, wide=1.0):
    """A soft echo, as in a wide valley or a hall. Mono stays mono, stereo gets a different echo on each side."""
    m = int(seconds * 1.3 * sr)
    t = np.arange(m) / sr
    stereo = x.ndim == 2
    n = len(x)
    out = np.zeros_like(x, dtype=float)
    shared = rng.standard_normal(m)
    for side in range(2 if stereo else 1):
        own = rng.standard_normal(m)
        noise = shared * (1.0 - wide) + own * wide
        answer = filtered(noise, sr, low_pass(dark, 1)) * np.exp(-6.9 * t / seconds)
        answer += 0.7 * filtered(noise, sr, low_pass(dark * 0.3, 1)) * np.exp(-6.9 * t / (seconds * 1.25))
        answer *= smooth(0.0, wait * 1.6, t - wait * 0.4)
        answer = filtered(answer, sr, high_pass(130.0, 2))
        answer /= np.sqrt(np.sum(answer ** 2))
        dry = x[:, side] if stereo else x
        if loop:
            folded = np.zeros(n)
            put(folded, answer, 0.0, sr, loop=True)
            echo = np.fft.irfft(np.fft.rfft(dry) * np.fft.rfft(folded), n)
        else:
            size = n + m
            echo = np.fft.irfft(np.fft.rfft(dry, size) * np.fft.rfft(answer, size), size)[:n]
        if stereo:
            out[:, side] = dry + wet * echo
        else:
            out = dry + wet * echo
    return out


# --- Voices of creatures -----------------------------------------------------------

def syllable(sr, rng, seconds, pitch, mouth, tilt=1.1, rough=0.0, growl=28.0, breath=0.05, shake=0.0, shake_rate=6.0,
        attack=0.03, release=0.10, buzz=0.0):
    """One sound of a throat. `pitch`: [(share of the length, Hz), ...]. `mouth`: resonances [(Hz, width, strength), ...]
    which may move: Hz can be a pair (from, to)."""
    t = times(seconds, sr)
    n = len(t)
    u = t / seconds
    f0 = curve(u, pitch) * (1.0 + shake * np.sin(TAU * shake_rate * t) * smooth(0.1, 0.35, u))
    slow = np.interp(t, np.arange(0, seconds + 0.02, 0.012), rng.standard_normal(len(np.arange(0, seconds + 0.02, 0.012))))
    f0 *= 1.0 + 0.004 * slow + 0.018 * rough * slow
    phase = TAU * np.cumsum(f0) / sr
    x = np.zeros(n)
    open_ = lambda g: sum(a / (1.0 + ((g - (m if np.isscalar(m) else m[0] + (m[1] - m[0]) * smooth(0, 1, np.sin(np.pi * u)))) / w) ** 2) for m, w, a in mouth) + 0.02
    top = sr * 0.42
    for k in range(1, 41):
        g = f0 * k
        if g.min() > top:
            break
        x += np.sin(k * phase + 0.6 * k) * open_(g) / k ** tilt * smooth(top, top * 0.85, g)
    if rough > 0.0: # the throat rattles
        rattle = growl * (1.0 + 0.15 * np.interp(t, np.linspace(0, seconds, 9), rng.standard_normal(9)))
        x *= 1.0 - rough * 0.62 * (0.5 + 0.5 * np.sin(TAU * np.cumsum(rattle) / sr)) ** 1.5
        x += rough * 0.30 * np.sin(0.5 * phase) * open_(f0 * 0.5 + 60.0)
    if buzz > 0.0:
        x *= 1.0 - buzz * (0.5 + 0.5 * np.sin(TAU * 62.0 * t))
    if breath > 0.0:
        middle = mouth[0][0] if np.isscalar(mouth[0][0]) else np.mean(mouth[0][0])
        x += (breath + 0.12 * rough) * band(n, sr, rng, min(middle * 1.8, top * 0.7), 0.7) * (np.sqrt(np.mean(x * x)) + 1e-6) * 2.0
    return x * swell(t, seconds, min(attack, seconds * 0.4), min(release, seconds * 0.6))


# --- Loudness and files ---------------------------------------------------------------

def heard(x, sr):
    """The sound as the ear weighs it: little of the low, a bit more of the high (close to the K curve of loudness meters)."""
    return filtered(x, sr, lambda f: high_pass(70.0, 1)(f) * (1.0 + 0.58 * smooth(700.0, 2600.0, f)), loop=True)


def loudness(x, sr, window=0.0):
    """dB of the whole, or with a window (s) of the loudest moment."""
    h = heard(x, sr)
    power = h * h if h.ndim == 1 else np.mean(h * h, axis=1)
    if window <= 0.0:
        return 10.0 * np.log10(np.mean(power) + 1e-12)
    m = min(max(int(window * sr), 1), len(power))
    sums = np.concatenate([[0.0], np.cumsum(power)])
    return 10.0 * np.log10(np.max(sums[m:] - sums[:-m]) / m + 1e-12)


def soften(x, limit=0.84):
    """Presses only what is above 60 % of the limit together, without hard edges."""
    knee = limit * 0.6
    a = np.abs(x)
    over = a > knee
    y = x.copy()
    y[over] = np.sign(x[over]) * (knee + (limit - knee) * np.tanh((a[over] - knee) / (limit - knee)))
    return y


def finish(x, sr, loop, level):
    """Brings a sound to its loudness: the loudest 60 ms of a short one, the mean of a loop."""
    x = x - np.mean(x, axis=0)
    if not loop:
        n = len(x)
        x = filtered(x, sr, high_pass(28.0, 2))
        fade = np.ones(n)
        a, b = min(int(0.0015 * sr), n // 4), n // 4 if n > 0.4 * sr else min(int(0.03 * sr), n // 3)
        fade[:a] = smooth(0, a, np.arange(a))
        fade[n - b:] = smooth(b, 0, np.arange(b))
        x = x * (fade[:, None] if x.ndim == 2 else fade)
    for _ in range(3): # pressing the peaks makes it a little softer again
        x = x * 10.0 ** ((level - loudness(x, sr, 0.0 if loop else 0.06)) / 20.0)
        x = soften(x)
    return x


def trim(x, sr, floor=-52.0):
    """Cuts off the silence at the end."""
    a = np.abs(x) if x.ndim == 1 else np.max(np.abs(x), axis=1)
    loud = np.nonzero(a > a.max() * 10.0 ** (floor / 20.0))[0]
    return x[:min(loud[-1] + int(0.03 * sr), len(x))]


def write_wav(path, x, sr, loop):
    """16 bit. A loop carries its points in the file, which Godot reads on import."""
    data = np.round(np.clip(x, -1.0, 1.0) * 32767.0).astype("<i2").tobytes()
    channels = 1 if x.ndim == 1 else 2
    n = len(x)
    body = b"WAVEfmt " + struct.pack("<IHHIIHH", 16, 1, channels, sr, sr * 2 * channels, 2 * channels, 16)
    if loop:
        body += b"smpl" + struct.pack("<I9I6I", 60, 0, 0, 1000000000 // sr, 60, 0, 0, 0, 1, 0, 0, 0, 0, n - 1, 0, 0)
    body += b"data" + struct.pack("<I", len(data)) + data
    with open(path, "wb") as file:
        file.write(b"RIFF" + struct.pack("<I", len(body)) + body)
