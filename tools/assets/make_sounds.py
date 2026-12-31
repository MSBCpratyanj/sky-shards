"""Makes every sound of the game: steps, tools, creatures, wind, rain and music (original, no recordings, no downloads).

    python tools/assets/make_sounds.py              all of them, about a minute
    python tools/assets/make_sounds.py step_ voice_  only files whose name begins like this
    python tools/assets/make_sounds.py --check      measures the files that are there and prints a table
    python tools/assets/make_sounds.py --pictures=C:/folder [name ...]   waveform and spectrum of each file as a PNG, to look at

Writes 16 bit WAV files into assets/audio. The same code always writes the same files. The building blocks are in
sound_kit.py. Which file is played when, and how loud, is in data/sounds.json; the voices of the creatures are described
there too ("voices"), with their size and temper from data/species.json. See docs/SOUND.md.
"""
import json
import sys
import wave
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np

from sound_kit import (TAU, band, bell, choir, curve, drop, drum, filtered, finish, flute, glass, high_pass, hit, loudness, low_pass,
    mallet, midi, modes, moving, pad, pluck, put, rng_for, room, smooth, swell, syllable, times, trim, wander, write_wav)

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio"
SR = 22050 # most of them
WARM = 16000 # fanfares, wind, deep voices: they have nothing above 8 kHz
BED = 12000 # music, and what rumbles
LEVEL = { "effects": -16.0, "interface": -16.0, "voices": -16.0, "ambience": -22.0, "phrase": -15.0, "music": -20.0 }

SOUNDS = {} # name -> (folder, function, rate, loop, level)


def sound(name, folder="effects", count=1, rate=SR, loop=False, level=None):
    """Registers a function that makes `count` variants; it gets a random generator and the number of the variant."""
    def add(make):
        for i in range(count):
            file = f"{name}_{i + 1}" if count > 1 else name
            SOUNDS[file] = (folder, make, i, rate, loop, LEVEL[folder] if level is None else level)
        return make
    return add


# --- Steps, jumping, water -------------------------------------------------------------

@sound("step_grass", count=5)
def step_grass(r, i):
    t = times(0.24, SR)
    x = 0.8 * band(len(t), SR, r, 2300 + 250 * r.random(), 0.75, -2) * hit(t, 0.012, 0.030)
    x += 0.5 * band(len(t), SR, r, 3300, 0.6) * hit(np.maximum(t - 0.055 - 0.02 * r.random(), 0), 0.014, 0.028)
    x += 1.1 * np.sin(TAU * (92 + 8 * r.random()) * t) * hit(t, 0.006, 0.028)
    return x


@sound("step_earth", count=4)
def step_earth(r, i):
    t = times(0.22, SR)
    x = 0.7 * band(len(t), SR, r, 1100 + 200 * r.random(), 0.9, -3) * hit(t, 0.006, 0.026)
    for k in range(6): # grains
        put(x, 0.35 * r.random() * modes(0.03, SR, [(1500 + 1800 * r.random(), 1, 0.004)]), 0.02 + 0.09 * r.random(), SR)
    return x + 1.3 * np.sin(TAU * (100 + 9 * r.random()) * t) * hit(t, 0.005, 0.030)


@sound("step_stone", count=5)
def step_stone(r, i):
    t = times(0.20, SR)
    s = 1.0 + 0.10 * (r.random() - 0.5)
    x = modes(0.20, SR, [(330 * s, 0.8, 0.018), (790 * s, 0.6, 0.012), (1510 * s, 0.35, 0.008), (2450 * s, 0.16, 0.005)], 0.0025)
    x += 0.35 * band(len(t), SR, r, 1700, 0.8, -2) * hit(t, 0.004, 0.014)
    x += 0.16 * band(len(t), SR, r, 2600, 0.6) * hit(np.maximum(t - 0.045, 0), 0.010, 0.022)
    return x + 0.9 * np.sin(TAU * 128 * s * t) * hit(t, 0.004, 0.024)


@sound("step_wood", count=5)
def step_wood(r, i):
    t = times(0.28, SR)
    s = 1.0 + 0.14 * (r.random() - 0.5)
    x = modes(0.28, SR, [(152 * s, 1.0, 0.045), (287 * s, 0.7, 0.036), (468 * s, 0.35, 0.024), (905 * s, 0.14, 0.012)], 0.004)
    return x + 0.20 * band(len(t), SR, r, 1200, 0.9, -3) * hit(t, 0.005, 0.016)


@sound("step_water", count=5)
def step_water(r, i):
    t = times(0.42, SR)
    x = 0.55 * moving(len(t), SR, r, lambda s: 1300 - 900 * s, 0.8) * hit(t, 0.02, 0.055)
    for k in range(9):
        put(x, drop(420 + 900 * r.random(), SR, 0.25 + 0.4 * r.random(), 0.012 + 0.022 * r.random(), 0.7), 0.03 + 0.20 * r.random() ** 1.4, SR)
    return x


@sound("jump", count=3)
def jump(r, i):
    t = times(0.26, SR)
    x = 0.8 * moving(len(t), SR, r, lambda s: 520 + 2600 * s, 0.7) * swell(t, 0.26, 0.05, 0.19)
    return x + 0.5 * np.sin(TAU * 105 * t) * hit(t, 0.006, 0.025)


@sound("land", count=3)
def land(r, i):
    t = times(0.34, SR)
    x = 1.5 * drum(74 + 5 * r.random(), SR, 1.0, 0.06)[:len(t)]
    x = np.pad(x, (0, len(t) - len(x)))
    return x + 0.42 * band(len(t), SR, r, 1500, 1.0, -3) * hit(t, 0.008, 0.045)


@sound("land_hard", count=2)
def land_hard(r, i):
    t = times(0.6, SR)
    x = np.zeros(len(t))
    put(x, 1.6 * drum(58, SR, 1.0, 0.12, 0.3, r), 0, SR)
    x += 0.5 * band(len(t), SR, r, 800, 1.2, -3) * hit(t, 0.006, 0.075)
    for k in range(8):
        put(x, 0.30 * r.random() * modes(0.05, SR, [(700 + 1500 * r.random(), 1, 0.008)]), 0.05 + 0.22 * r.random(), SR)
    return x


@sound("splash", count=2)
def splash(r, i):
    t = times(1.1, SR)
    x = moving(len(t), SR, r, lambda s: 900 + 1900 * np.exp(-s * 5), 1.0) * hit(t, 0.014, 0.16)
    x += 0.9 * np.sin(TAU * np.cumsum(150 - 60 * smooth(0, 0.2, t)) / SR) * hit(t, 0.01, 0.07)
    for k in range(34):
        put(x, drop(380 + 1100 * r.random(), SR, 0.10 + 0.36 * r.random(), 0.012 + 0.03 * r.random(), 0.8), 0.08 + 0.75 * r.random() ** 1.5, SR)
    return x


@sound("swim", count=4)
def swim(r, i):
    t = times(0.75, SR)
    x = 0.8 * moving(len(t), SR, r, lambda s: 480 + 700 * np.sin(np.pi * min(s / 0.6, 1)), 0.7) * swell(t, 0.75, 0.20, 0.5)
    for k in range(9):
        put(x, drop(330 + 520 * r.random(), SR, 0.10 + 0.25 * r.random(), 0.02 + 0.03 * r.random(), 0.8), 0.12 + 0.45 * r.random(), SR)
    return x


# --- Gathering --------------------------------------------------------------------------

@sound("beam", loop=True, level=-24.0)
def beam(r, i):
    n = 3 * SR
    t = np.arange(n) / SR
    x = np.zeros(n)
    for f, a, m in [(294, 1.0, 3), (294 + 2 / 3, 0.7, 2), (440, 0.7, 4), (440 - 1 / 3, 0.5, 5), (587, 0.35, 7), (881, 0.14, 8), (1174, 0.07, 9)]:
        x += a * np.sin(TAU * f * t + f) * (0.72 + 0.28 * np.sin(TAU * m * t / 3 + f))
    x *= 0.86 + 0.14 * np.sin(TAU * 9 * t)
    return x + 0.30 * band(n, SR, r, 2600, 0.5) * wander(n, r, 6, 0.4, 1.0)


@sound("chip_wood", count=3)
def chip_wood(r, i):
    s = 1.0 + 0.2 * (r.random() - 0.5)
    x = modes(0.20, SR, [(410 * s, 1.0, 0.020), (735 * s, 0.6, 0.014), (1240 * s, 0.3, 0.008)], 0.003)
    t = times(0.20, SR)
    return x + 0.25 * band(len(t), SR, r, 2200, 0.8) * hit(t, 0.004, 0.018)


@sound("chip_stone", count=3)
def chip_stone(r, i):
    s = 1.0 + 0.2 * (r.random() - 0.5)
    x = modes(0.18, SR, [(880 * s, 0.8, 0.014), (1490 * s, 0.6, 0.010), (2630 * s, 0.25, 0.006)], 0.0025)
    t = times(0.18, SR)
    x += 0.8 * np.sin(TAU * 190 * t) * hit(t, 0.003, 0.018)
    return x + 0.25 * band(len(t), SR, r, 1500, 1.0, -2) * hit(t, 0.004, 0.024)


@sound("chip_crystal", count=3)
def chip_crystal(r, i):
    note = midi([86, 81, 88][i])
    x = 0.8 * glass(note, SR, 1.0, 0.16, 0.004)
    put(x, 0.35 * glass(note * 1.5, SR, 1.0, 0.12, 0.004), 0.03, SR)
    return x


@sound("tree_fall", count=2)
def tree_fall(r, i):
    x = np.zeros(int(2.5 * SR))
    t = np.arange(len(x)) / SR
    for k in range(12): # the trunk gives way
        s = 0.8 + 0.5 * r.random()
        at = 0.05 + 0.62 * (k / 12) ** 0.7 + 0.03 * r.random()
        put(x, (0.25 + 0.4 * r.random()) * modes(0.16, SR, [(240 * s, 1, 0.022), (520 * s, 0.6, 0.014), (980 * s, 0.35, 0.007)], 0.003), at, SR)
    creak = syllable(SR, r, 0.75, [(0, 120), (0.6, 96), (1, 74)], [(420, 130, 1), (900, 200, 0.4)], 0.9, 0.5, 19, 0.02)
    put(x, 0.20 * creak / np.abs(creak).max(), 0.05, SR)
    x += 0.75 * moving(len(x), SR, r, lambda s: 2600 - 900 * s, 0.9) * smooth(0.45, 1.05, t) * np.exp(-np.maximum(t - 1.05, 0) / 0.30)
    put(x, 2.1 * drum(52, SR, 1.0, 0.20, 0.25, r), 1.05, SR)
    put(x, 0.8 * modes(0.4, SR, [(118, 1, 0.09), (196, 0.6, 0.06), (331, 0.3, 0.04)], 0.004), 1.06, SR)
    put(x, 0.7 * drum(60, SR, 1.0, 0.10), 1.30, SR)
    return x


@sound("rock_break", count=2)
def rock_break(r, i):
    x = np.zeros(int(1.5 * SR))
    t = np.arange(len(x)) / SR
    put(x, 1.6 * drum(66, SR, 1.0, 0.13, 0.4, r), 0, SR)
    x += 0.7 * band(len(x), SR, r, 900, 1.2, -3) * hit(t, 0.004, 0.085)
    for k in range(30): # pieces roll away
        s = 0.7 + 0.9 * r.random()
        put(x, (0.7 * (1 - k / 34)) * r.random() * modes(0.09, SR, [(520 * s, 1, 0.013), (1130 * s, 0.5, 0.008), (1900 * s, 0.2, 0.005)], 0.002), 0.03 + 0.95 * (k / 30) ** 1.4, SR)
    return x


@sound("crystal_break", count=2)
def crystal_break(r, i):
    x = np.zeros(int(2.0 * SR))
    notes = [74, 78, 81, 86, 88, 90, 93, 98]
    for k in range(14):
        put(x, (0.8 - 0.045 * k) * glass(midi(notes[r.integers(len(notes))]), SR, 1.0, 0.35 + 0.3 * r.random(), 0.004), 0.0 if k < 2 else 0.02 + 0.55 * r.random() ** 1.3, SR)
    t = np.arange(len(x)) / SR
    x += 0.8 * np.sin(TAU * 160 * t) * hit(t, 0.004, 0.03)
    x += 0.18 * band(len(x), SR, r, 3800, 0.7) * hit(t, 0.004, 0.05)
    return room(x, SR, 1.1, 0.16, r)


@sound("pick", count=4)
def pick(r, i):
    x = np.zeros(int(0.32 * SR))
    t = np.arange(len(x)) / SR
    x += 0.32 * band(len(x), SR, r, 2700, 0.7) * hit(t, 0.012, 0.030)
    put(x, 0.9 * drop([480, 540, 600, 520][i], SR, 1.0, 0.022, 0.55), 0.035, SR)
    return x


@sound("pickup", count=3)
def pickup(r, i):
    x = np.zeros(int(0.8 * SR))
    a, b = [(74, 81), (76, 83), (78, 86)][i]
    put(x, 0.6 * mallet(midi(a), SR, 1.0, 0.6, 0.5), 0.0, SR)
    put(x, 0.5 * mallet(midi(b), SR, 1.0, 0.6, 0.5), 0.065, SR)
    return x


# --- Building and making -------------------------------------------------------------------

@sound("place_wood", count=3)
def place_wood(r, i):
    s = 1.0 + 0.12 * (r.random() - 0.5)
    x = np.zeros(int(0.5 * SR))
    knock = modes(0.4, SR, [(118 * s, 1.0, 0.075), (223 * s, 0.75, 0.055), (372 * s, 0.45, 0.034), (690 * s, 0.2, 0.017)], 0.004)
    put(x, knock, 0.0, SR)
    put(x, 0.45 * modes(0.3, SR, [(171 * s, 1.0, 0.05), (322 * s, 0.6, 0.032), (610 * s, 0.25, 0.018)], 0.004), 0.085, SR)
    t = np.arange(len(x)) / SR
    return x + 0.16 * band(len(x), SR, r, 1500, 0.9, -3) * hit(t, 0.005, 0.022)


@sound("place_stone", count=3)
def place_stone(r, i):
    s = 1.0 + 0.12 * (r.random() - 0.5)
    x = np.zeros(int(0.55 * SR))
    t = np.arange(len(x)) / SR
    put(x, 1.4 * drum(78 * s, SR, 1.0, 0.075, 0.3, r), 0.0, SR)
    put(x, 0.7 * modes(0.2, SR, [(345 * s, 1, 0.022), (742 * s, 0.6, 0.014), (1330 * s, 0.3, 0.008)], 0.003), 0.0, SR)
    x += 0.26 * band(len(x), SR, r, 950, 0.8, -2) * swell(t, 0.30, 0.06, 0.2) # it settles
    return x


@sound("place_crystal", count=2)
def place_crystal(r, i):
    x = np.zeros(int(1.4 * SR))
    for k, note in enumerate([[62, 69, 74, 81], [62, 69, 78, 83]][i]):
        put(x, [0.8, 0.6, 0.45, 0.3][k] * glass(midi(note), SR, 1.0, 0.55, 0.008), 0.045 * k, SR)
    put(x, 0.9 * drum(82, SR, 1.0, 0.06), 0, SR)
    return room(x, SR, 1.0, 0.14, r)


@sound("remove_wood", count=2)
def remove_wood(r, i):
    x = np.zeros(int(0.7 * SR))
    for k in range(7):
        s = 0.8 + 0.6 * r.random()
        put(x, (0.9 - 0.1 * k) * modes(0.2, SR, [(196 * s, 1, 0.030), (402 * s, 0.6, 0.020), (820 * s, 0.25, 0.010)], 0.003), [0, 0.05, 0.11, 0.19, 0.25, 0.33, 0.42][k] + 0.02 * r.random(), SR)
    t = np.arange(len(x)) / SR
    return x + 0.22 * band(len(x), SR, r, 1900, 0.8, -2) * hit(t, 0.02, 0.07)


@sound("remove_stone", count=2)
def remove_stone(r, i):
    x = np.zeros(int(0.8 * SR))
    put(x, 0.9 * drum(84, SR, 1.0, 0.07, 0.3, r), 0, SR)
    for k in range(13):
        s = 0.7 + 0.8 * r.random()
        put(x, (0.7 - 0.045 * k) * modes(0.1, SR, [(430 * s, 1, 0.017), (930 * s, 0.6, 0.011), (1650 * s, 0.25, 0.006)], 0.0025), 0.02 + 0.5 * r.random(), SR)
    t = np.arange(len(x)) / SR
    return x + 0.25 * band(len(x), SR, r, 800, 1.0, -3) * hit(t, 0.02, 0.09)


@sound("door", count=2)
def door(r, i):
    x = np.zeros(int(0.65 * SR))
    creak = syllable(SR, r, 0.38, [(0, 150), (0.5, 205 if i == 0 else 165), (1, 185 if i == 0 else 128)], [(620, 160, 1), (1250, 220, 0.4)], 0.9, 0.35, 34, 0.03, attack=0.08, release=0.2)
    put(x, 0.22 * creak / np.abs(creak).max(), 0.03, SR)
    put(x, 0.8 * modes(0.3, SR, [(140, 1, 0.055), (262, 0.6, 0.036), (520, 0.3, 0.018)], 0.004), 0.36 if i else 0.0, SR)
    return x


@sound("craft", count=2)
def craft(r, i):
    x = np.zeros(int(1.5 * SR))
    for k, at in enumerate([0.0, 0.17, 0.34]): # a small hammer
        put(x, 0.6 * modes(0.3, SR, [(520, 1, 0.03), (1190, 0.45, 0.045), (2210, 0.15, 0.03)], 0.003), at, SR)
        put(x, 0.7 * modes(0.2, SR, [(165, 1, 0.04), (300, 0.5, 0.025)], 0.004), at, SR)
    for k, note in enumerate([[69, 74, 78], [71, 74, 81]][i]):
        put(x, 0.55 * mallet(midi(note), SR, 1.0, 0.5, 0.9), 0.50 + 0.09 * k, SR)
    return room(x, SR, 0.9, 0.12, r)


@sound("crate_open")
def crate_open(r, i):
    x = np.zeros(int(0.6 * SR))
    put(x, 0.7 * modes(0.25, SR, [(230, 1, 0.035), (455, 0.6, 0.022), (890, 0.25, 0.012)], 0.004), 0.0, SR)
    creak = syllable(SR, r, 0.30, [(0, 175), (1, 262)], [(700, 170, 1), (1350, 240, 0.4)], 0.9, 0.3, 38, 0.03, attack=0.08, release=0.16)
    put(x, 0.17 * creak / np.abs(creak).max(), 0.08, SR)
    put(x, 0.35 * modes(0.2, SR, [(180, 1, 0.04), (340, 0.5, 0.025)], 0.005), 0.36, SR)
    return x


@sound("crate_close")
def crate_close(r, i):
    x = np.zeros(int(0.5 * SR))
    put(x, 1.0 * modes(0.35, SR, [(126, 1, 0.065), (238, 0.7, 0.045), (430, 0.35, 0.024), (820, 0.15, 0.012)], 0.004), 0.05, SR)
    put(x, 0.3 * modes(0.1, SR, [(980, 1, 0.012), (1720, 0.4, 0.008)], 0.003), 0.14, SR)
    return x


# --- Player ----------------------------------------------------------------------------------

@sound("eat", count=3)
def eat(r, i):
    x = np.zeros(int(0.75 * SR))
    for bite in range(3):
        at = 0.02 + 0.22 * bite + 0.02 * r.random()
        for k in range(7):
            put(x, (0.35 + 0.4 * r.random()) * modes(0.05, SR, [(620 + 900 * r.random(), 1, 0.007)], 0.002), at + 0.055 * r.random(), SR)
        t = times(0.12, SR)
        put(x, 0.55 * band(len(t), SR, r, 1500, 0.8, -2) * hit(t, 0.008, 0.026), at, SR)
    return filtered(x, SR, low_pass(3600, 2))


@sound("hurt", count=3)
def hurt(r, i):
    f = [205, 188, 220][i]
    x = np.zeros(int(0.45 * SR))
    put(x, 0.9 * drum(92, SR, 1.0, 0.05, 0.4, r), 0, SR)
    voice = syllable(SR, r, 0.24, [(0, f * 1.18), (0.25, f * 1.06), (1, f * 0.72)], [(610, 110, 1), (1150, 160, 0.5), (2500, 300, 0.12)], 0.9, 0.15, 40, 0.10, attack=0.012, release=0.14)
    put(x, 0.75 * voice / np.abs(voice).max(), 0.015, SR)
    return x


@sound("faint", rate=WARM)
def faint(r, i):
    x = np.zeros((int(3.2 * WARM), 2))
    for k, (note, at) in enumerate([(69, 0), (66, 0.28), (62, 0.60), (57, 1.0)]):
        put(x, 0.6 * mallet(midi(note), WARM, 1.0, 0.9, 1.6), at, WARM, 0.4 + 0.07 * k)
    put(x, 0.25 * pad(midi(50), WARM, 3.2, r, 0.6, 2.0, 500), 0.0, WARM)
    return room(x, WARM, 2.2, 0.5, r)


@sound("glider_open")
def glider_open(r, i):
    t = times(0.6, SR)
    x = moving(len(t), SR, r, lambda s: 380 + 1100 * np.exp(-s * 6), 0.8) * hit(t, 0.03, 0.11)
    for at in [0.0, 0.055, 0.10]: # cloth fills with air
        x += 0.8 * band(len(t), SR, r, 260, 0.7) * hit(np.maximum(t - at, 0), 0.008, 0.035)
    return x


@sound("glider_close")
def glider_close(r, i):
    t = times(0.42, SR)
    return moving(len(t), SR, r, lambda s: 1300 - 1900 * min(s, 0.42), 0.7) * swell(t, 0.42, 0.06, 0.3) + 0.6 * band(len(t), SR, r, 220, 0.7) * hit(np.maximum(t - 0.16, 0), 0.01, 0.04)


@sound("air_jump", count=2)
def air_jump(r, i):
    t = times(0.5, SR)
    x = 0.8 * moving(len(t), SR, r, lambda s: 700 + 1900 * s, 0.6) * swell(t, 0.5, 0.06, 0.4)
    put(x, 0.35 * glass(midi([81, 83][i]), SR, 1.0, 0.25), 0.02, SR)
    return x


@sound("hook_shoot")
def hook_shoot(r, i):
    t = times(0.5, SR)
    x = 0.8 * moving(len(t), SR, r, lambda s: 900 + 2200 * s, 0.6) * swell(t, 0.5, 0.02, 0.42)
    put(x, 1.0 * modes(0.2, SR, [(210, 1, 0.03), (470, 0.6, 0.02), (1220, 0.2, 0.02)], 0.002), 0, SR)
    return x


@sound("hook_hold")
def hook_hold(r, i):
    x = modes(0.8, SR, [(540, 0.8, 0.05), (1130, 0.55, 0.11), (1720, 0.3, 0.15), (2710, 0.12, 0.09)], 0.002)
    t = np.arange(len(x)) / SR
    x += 1.0 * np.sin(TAU * 118 * t) * hit(t, 0.003, 0.035)
    return x + 0.35 * band(len(x), SR, r, 1200, 1.0, -2) * hit(t, 0.003, 0.02)


@sound("hook_reel", loop=True, level=-24.0)
def hook_reel(r, i):
    n = int(1.5 * SR)
    x = 0.5 * band(n, SR, r, 1500, 0.6) * wander(n, r, 5, 0.6, 1.0)
    for k in range(30): # a ratchet
        put(x, (0.8 + 0.3 * r.random()) * modes(0.05, SR, [(690, 1, 0.006), (1480, 0.4, 0.005)], 0.002), k / 20.0, SR, loop=True)
    return x


@sound("hook_free")
def hook_free(r, i):
    t = times(0.35, SR)
    x = 0.6 * moving(len(t), SR, r, lambda s: 2000 - 3200 * min(s, 0.35), 0.6) * swell(t, 0.35, 0.03, 0.28)
    put(x, 0.7 * modes(0.12, SR, [(640, 1, 0.014), (1310, 0.5, 0.012)], 0.002), 0, SR)
    return x


# --- Fighting ----------------------------------------------------------------------------------

@sound("swing", count=4)
def swing(r, i):
    long = 0.30
    t = times(long, SR)
    top = 1500 + 260 * i
    x = moving(len(t), SR, r, lambda s: 380 + top * np.sin(np.pi * min(s / long, 1)) ** 2, 0.5, size=256) * swell(t, long, 0.11, 0.17)
    return x


@sound("swing_star", count=3)
def swing_star(r, i):
    long = 0.42
    t = times(long, SR)
    x = moving(len(t), SR, r, lambda s: 320 + 1500 * np.sin(np.pi * min(s / long, 1)) ** 2, 0.55, size=256) * swell(t, long, 0.15, 0.24)
    for k, note in enumerate([[74, 81], [76, 83], [78, 86]][i]):
        put(x, 0.20 * glass(midi(note), SR, 1.0, 0.35, 0.03), 0.07 + 0.03 * k, SR)
    return x


@sound("thrust", count=3)
def thrust(r, i):
    t = times(0.26, SR)
    x = moving(len(t), SR, r, lambda s: 700 + 6500 * s, 0.45, size=256) * swell(t, 0.26, 0.10, 0.09)
    return x + 0.4 * np.sin(TAU * 120 * t) * hit(np.maximum(t - 0.05, 0), 0.02, 0.03)


@sound("punch", count=2)
def punch(r, i):
    t = times(0.2, SR)
    return moving(len(t), SR, r, lambda s: 500 + 2400 * s, 0.6, size=256) * swell(t, 0.2, 0.08, 0.10)


@sound("shot_energy", count=3)
def shot_energy(r, i):
    """Warm, like a struck glass that flies away."""
    x = np.zeros(int(0.7 * SR))
    t = np.arange(len(x)) / SR
    f = [560, 590, 530][i]
    phase = TAU * np.cumsum(f * (0.62 + 0.95 * np.exp(-t / 0.055))) / SR
    x += (np.sin(phase) + 0.35 * np.sin(2 * phase + 0.5) + 0.10 * np.sin(3.01 * phase)) * hit(t, 0.004, 0.085)
    x += 0.5 * moving(len(x), SR, r, lambda s: 2600 * np.exp(-s * 5) + 500, 0.6) * hit(t, 0.004, 0.07)
    put(x, 0.9 * drum(88, SR, 1.0, 0.05), 0, SR)
    put(x, 0.12 * glass(midi(86 + i), SR, 1.0, 0.35), 0.02, SR)
    return room(x, SR, 0.7, 0.12, r)


@sound("shot_string", count=2)
def shot_string(r, i):
    x = pluck(midi(45 + 2 * i), SR, 0.9, 0.9, 0.22)[:int(0.5 * SR)]
    t = np.arange(len(x)) / SR
    x += 0.5 * modes(len(x) / SR, SR, [(240, 1, 0.022), (560, 0.6, 0.014)], 0.002)[:len(x)]
    return x + 0.55 * moving(len(x), SR, r, lambda s: 1200 + 2200 * s, 0.5) * swell(t, len(x) / SR, 0.02, 0.35) * 0.6


@sound("shot_hit", count=2)
def shot_hit(r, i):
    x = np.zeros(int(0.6 * SR))
    t = np.arange(len(x)) / SR
    x += 0.6 * band(len(x), SR, r, 1100, 1.0, -2) * hit(t, 0.003, 0.03)
    put(x, 0.9 * drum(105, SR, 1.0, 0.04), 0, SR)
    put(x, 0.4 * glass(midi([79, 81][i]), SR, 1.0, 0.25, 0.004), 0.004, SR)
    return x


@sound("strike", count=4)
def strike(r, i):
    """A blow that lands: dull, never wet or sharp."""
    x = np.zeros(int(0.4 * SR))
    t = np.arange(len(x)) / SR
    put(x, 1.3 * drum(88 + 7 * i, SR, 1.0, 0.055, 0.5, r), 0, SR)
    x += 0.45 * band(len(x), SR, r, 720 + 130 * i, 0.9, -2) * hit(t, 0.003, 0.030)
    put(x, 0.35 * modes(0.12, SR, [(310 + 20 * i, 1, 0.018), (660, 0.5, 0.011)], 0.002), 0.004, SR)
    return x


@sound("weapon_empty")
def weapon_empty(r, i):
    x = np.zeros(int(0.22 * SR))
    put(x, 0.7 * modes(0.08, SR, [(760, 1, 0.010), (1530, 0.4, 0.007)], 0.002), 0, SR)
    put(x, 0.5 * modes(0.1, SR, [(420, 1, 0.014), (900, 0.4, 0.009)], 0.002), 0.075, SR)
    return x


# --- Bosses -----------------------------------------------------------------------------------------------------

def blow(r, seconds, sr, low, body, long, grit=0.5):
    """Something very heavy meets stone: a deep push, the floor that answers, crumbs."""
    t = times(seconds, sr)
    x = 1.5 * np.sin(TAU * np.cumsum(low * (1.0 + 0.9 * np.exp(-t / 0.05))) / sr) * hit(t, 0.004, long)
    x += 1.1 * band(len(t), sr, r, body, 0.9, -3) * hit(t, 0.004, long * 0.45)
    x += 0.5 * band(len(t), sr, r, body * 0.35, 0.7) * hit(np.maximum(t - 0.05, 0), 0.05, long * 1.3)
    for k in range(int(26 * grit)):
        put(x, grit * 0.35 * r.random() * modes(0.09, sr, [(420 + 1900 * r.random(), 1, 0.012), (900 + 2600 * r.random(), 0.5, 0.006)]), 0.05 + (seconds - 0.25) * r.random() ** 2, sr)
    return x


@sound("boss_roar", count=2, rate=WARM, level=-13.0)
def boss_roar(r, i):
    """Two throats at once, one of them too deep to be sung, in a hall of stone."""
    long = [2.5, 2.1][i]
    x = np.zeros(int((long + 0.6) * WARM))
    for pitch, power, late in [(41, 1.0, 0.0), (62, 0.8, 0.03), (98, 0.42, 0.06)]:
        part = syllable(WARM, r, long - late, [(0, pitch * 0.8), (0.14, pitch * 1.32), (0.55, pitch * 1.12), (1, pitch * 0.62)],
            [((330, 720), 170, 1.0), (1180, 260, 0.6), (2500, 420, 0.14)], 1.05, 0.85, 24.0, 0.16, 0.0, 5.0, 0.10, 0.9)
        put(x, power * part / (np.abs(part).max() + 1e-9), late, WARM)
    t = np.arange(len(x)) / WARM
    x += 0.35 * moving(len(x), WARM, r, lambda s: 330 + 520 * np.sin(np.pi * min(s / long, 1)), 0.7) * swell(t, long + 0.4, 0.15, 1.2)
    return room(x, WARM, 2.4, 0.42, r, 2200)


@sound("boss_slam", count=3, level=-13.0)
def boss_slam(r, i):
    return room(blow(r, 1.5, SR, 38 + 4 * i, 420 + 60 * i, 0.26, 0.9), SR, 1.6, 0.25, r, 1800)


@sound("boss_step", count=3, level=-17.0)
def boss_step(r, i):
    return blow(r, 0.7, SR, 46 + 3 * i, 300, 0.12, 0.35)


@sound("boss_break", count=2, level=-14.0)
def boss_break(r, i):
    """A plate or a pillar gives way: a crack, then the pieces."""
    x = np.zeros(int(1.9 * SR))
    put(x, 1.0 * modes(0.4, SR, [(210, 1, 0.06), (530, 0.9, 0.035), (1240, 0.6, 0.018), (2900, 0.35, 0.008)], 0.0015), 0, SR)
    put(x, 0.8 * blow(r, 1.0, SR, 52, 600, 0.16, 0.5), 0.05, SR)
    for k in range(16):
        s = 0.7 + 0.9 * r.random()
        put(x, (0.6 - 0.025 * k) * r.random() * modes(0.22, SR, [(260 * s, 1, 0.03), (690 * s, 0.6, 0.018), (1650 * s, 0.3, 0.008)], 0.002), 0.16 + 1.3 * (k / 16.0) ** 1.3 + 0.06 * r.random(), SR)
    return room(x, SR, 1.2, 0.2, r)


@sound("boss_dig", rate=WARM, level=-15.0)
def boss_dig(r, i):
    """Sand closes over something long."""
    t = times(2.2, WARM)
    x = moving(len(t), WARM, r, lambda s: 1500 - 1150 * min(s / 1.6, 1), 1.0) * swell(t, 2.2, 0.12, 1.3) * (0.75 + 0.25 * np.sin(TAU * 7.0 * t))
    return x + 0.9 * band(len(t), WARM, r, 70, 0.6) * swell(t, 2.2, 0.3, 1.1)


@sound("boss_burst", count=2, level=-13.0)
def boss_burst(r, i):
    """It breaks out of the floor: push, tear, and the sand that comes down again."""
    x = np.zeros(int(2.3 * SR))
    put(x, 1.2 * blow(r, 1.2, SR, 44, 520, 0.24, 0.8), 0, SR)
    t = times(2.2, SR)
    put(x, 0.75 * moving(len(t), SR, r, lambda s: 700 + 2400 * np.exp(-s * 3), 1.0) * hit(t, 0.03, 0.34), 0, SR)
    put(x, 0.22 * band(len(t), SR, r, 3200, 0.7) * swell(t, 2.2, 0.7, 1.2), 0.05, SR)
    return room(x, SR, 1.4, 0.22, r)


@sound("boss_wind", rate=WARM, level=-16.0)
def boss_wind(r, i):
    """Air that is drawn in or thrown."""
    t = times(2.4, WARM)
    x = moving(len(t), WARM, r, lambda s: 320 + 1300 * np.sin(np.pi * min(s / 2.4, 1)) ** 1.5, 0.45) * swell(t, 2.4, 0.7, 0.9)
    return x + 0.5 * band(len(t), WARM, r, 190, 0.5) * swell(t, 2.4, 0.5, 1.0)


@sound("boss_swing", count=2, level=-16.0)
def boss_swing(r, i):
    t = times(0.8, SR)
    return moving(len(t), SR, r, lambda s: 240 + 1300 * np.exp(-((s - 0.34) / 0.13) ** 2), 0.6) * swell(t, 0.8, 0.28, 0.4)


@sound("boss_spit", count=2, level=-15.0)
def boss_spit(r, i):
    t = times(0.9, SR)
    x = 0.8 * moving(len(t), SR, r, lambda s: 2600 * np.exp(-s * 5) + 420, 0.7) * hit(t, 0.012, 0.14)
    return x + 1.2 * np.sin(TAU * np.cumsum(70 + 150 * np.exp(-t / 0.06)) / SR) * hit(t, 0.006, 0.11)


@sound("boss_splat", count=2, level=-16.0)
def boss_splat(r, i):
    """Something molten lands and goes on hissing."""
    x = np.zeros(int(1.8 * SR))
    t = times(1.8, SR)
    x += 0.9 * band(len(t), SR, r, 380, 0.9, -2) * hit(t, 0.006, 0.09) + 0.28 * band(len(t), SR, r, 3600, 0.8) * hit(np.maximum(t - 0.05, 0), 0.06, 0.45)
    for k in range(12):
        put(x, drop(130 + 260 * r.random(), SR, 0.5 * r.random(), 0.04 + 0.05 * r.random(), 0.6), 0.05 + 1.1 * r.random(), SR)
    return x


@sound("boss_vent", rate=WARM, level=-15.0)
def boss_vent(r, i):
    """Steam under pressure, and the fire behind it."""
    t = times(2.8, WARM)
    x = 0.8 * moving(len(t), WARM, r, lambda s: 2600 - 900 * min(s / 2.5, 1), 0.7) * swell(t, 2.8, 0.06, 1.9)
    x += 0.8 * band(len(t), WARM, r, 150, 0.7) * swell(t, 2.8, 0.2, 1.2) * (0.7 + 0.3 * np.interp(t, np.linspace(0, 2.8, 40), r.standard_normal(40)))
    return x


@sound("boss_rumble", rate=BED, level=-15.0)
def boss_rumble(r, i):
    t = times(2.6, BED)
    x = 1.2 * band(len(t), BED, r, 55, 0.6) * swell(t, 2.6, 0.7, 1.0)
    x += 0.4 * band(len(t), BED, r, 210, 0.8, -3) * swell(t, 2.6, 1.0, 0.8)
    return x * (0.8 + 0.2 * np.sin(TAU * 9.0 * t))


@sound("boss_ice", count=2, level=-15.0)
def boss_ice(r, i):
    """Ice shoots up: a rising crackle and a clear ring."""
    x = np.zeros(int(1.5 * SR))
    for k in range(18):
        s = 0.8 + 1.1 * k / 18.0 + 0.2 * r.random()
        put(x, 0.55 * r.random() * modes(0.16, SR, [(980 * s, 1, 0.018), (2310 * s, 0.6, 0.010), (3720 * s, 0.3, 0.005)], 0.0012), 0.30 * (k / 18.0) + 0.02 * r.random(), SR)
    put(x, 0.35 * glass(midi(79 + 3 * i), SR, 1.0, 0.5), 0.26, SR)
    return room(x, SR, 1.3, 0.3, r, 4200) + 0.0


@sound("boss_shatter", count=2, level=-14.0)
def boss_shatter(r, i):
    """Glass or crystal bursts."""
    x = np.zeros(int(1.7 * SR))
    t = times(0.4, SR)
    put(x, 0.6 * band(len(t), SR, r, 3000, 0.8) * hit(t, 0.002, 0.05), 0, SR)
    for k in range(26):
        s = 0.6 + 1.6 * r.random()
        put(x, 0.5 * r.random() * modes(0.35, SR, [(1250 * s, 1, 0.05), (2870 * s, 0.5, 0.025), (4400 * s, 0.2, 0.01)], 0.0015), 0.9 * r.random() ** 2.2, SR)
    return room(x, SR, 1.2, 0.25, r, 4500)


@sound("boss_shield", level=-15.0)
def boss_shield(r, i):
    """A crust closes over it."""
    x = np.zeros(int(2.2 * SR))
    for k, note in enumerate([50, 57, 62, 69, 74]):
        put(x, 0.4 * glass(midi(note), SR, 1.0, 0.8, 0.05), 0.12 * k, SR)
    t = times(1.4, SR)
    put(x, 0.5 * moving(len(t), SR, r, lambda s: 700 + 2400 * min(s / 1.2, 1), 0.6) * swell(t, 1.4, 0.5, 0.4), 0, SR)
    return room(x, SR, 1.8, 0.35, r, 3800)


@sound("boss_shield_hit", count=2, level=-16.0)
def boss_shield_hit(r, i):
    """It does nothing: dull and glassy."""
    return modes(0.5, SR, [(410 + 40 * i, 1, 0.05), (1130 + 90 * i, 0.7, 0.05), (2020, 0.35, 0.03)], 0.002)


@sound("boss_snort", rate=WARM, level=-15.0)
def boss_snort(r, i):
    x = np.zeros(int(1.0 * WARM))
    for at, power in [(0.0, 0.8), (0.34, 1.0)]:
        t = times(0.42, WARM)
        put(x, power * (band(len(t), WARM, r, 620, 0.7) + 0.5 * band(len(t), WARM, r, 1700, 0.5)) * (0.7 + 0.3 * np.sin(TAU * 31 * t)) * swell(t, 0.42, 0.03, 0.3), at, WARM)
    return x


@sound("boss_breath", rate=WARM, level=-15.0)
def boss_breath(r, i):
    """A long breath of frost with grains in it."""
    t = times(3.0, WARM)
    x = moving(len(t), WARM, r, lambda s: 900 + 1100 * np.sin(np.pi * min(s / 3.0, 1)), 0.7) * swell(t, 3.0, 0.35, 0.8)
    for k in range(60):
        put(x, 0.10 * r.random() * modes(0.05, WARM, [(2500 + 3000 * r.random(), 1, 0.006)]), 0.2 + 2.4 * r.random(), WARM)
    return x


@sound("boss_weak", level=-14.0)
def boss_weak(r, i):
    """Now! Three clear notes that go up."""
    x = np.zeros(int(1.6 * SR))
    for k, note in enumerate([74, 81, 86]):
        put(x, (0.6 + 0.15 * k) * glass(midi(note), SR, 1.0, 0.7), 0.085 * k, SR)
        put(x, 0.4 * mallet(midi(note - 12), SR, 1.0, 0.3, 0.8), 0.085 * k, SR)
    return room(x, SR, 1.0, 0.25, r, 4500)


@sound("boss_weak_hit", count=3, level=-15.0)
def boss_weak_hit(r, i):
    """A blow that counts: a wet crack with a ring."""
    x = np.zeros(int(0.7 * SR))
    put(x, 1.0 * modes(0.3, SR, [(170, 1.2, 0.05), (640, 0.7, 0.02), (1500, 0.5, 0.012)], 0.0015), 0, SR)
    put(x, 0.55 * glass(midi([81, 83, 86][i]), SR, 1.0, 0.3, 0.004), 0.004, SR)
    return x


@sound("boss_stagger", level=-13.0)
def boss_stagger(r, i):
    """It loses its footing: a bell of stone, then the fall."""
    x = np.zeros(int(2.6 * SR))
    put(x, 0.9 * bell_of_stone(r), 0, SR)
    put(x, 1.2 * blow(r, 1.6, SR, 36, 380, 0.32, 0.9), 0.42, SR)
    return room(x, SR, 1.8, 0.3, r, 2600)


def bell_of_stone(r):
    return modes(1.6, SR, [(147, 1, 0.5), (294, 0.7, 0.4), (441, 0.5, 0.3), (613, 0.35, 0.2), (1210, 0.2, 0.08)], 0.003)


@sound("boss_phase", rate=WARM, level=-13.0)
def boss_phase(r, i):
    """The fight turns: drums, low voices, something cracks."""
    x = np.zeros((int(3.6 * WARM), 2))
    for at, power in [(0.0, 1.0), (0.22, 0.6), (0.44, 1.1)]:
        put(x, power * drum(46, WARM, 1.0, 0.4, 0.2, r), at, WARM)
    for note in (38, 45, 50, 53):
        put(x, 0.4 * choir(midi(note), WARM, 2.9, r, attack=0.35, release=1.6), 0.4, WARM)
    return room(x, WARM, 2.2, 0.4, r, 2600)


@sound("boss_end", rate=WARM, level=-13.0)
def boss_end(r, i):
    """It comes apart into light: the low goes out, a wide chord stays."""
    x = np.zeros((int(6.5 * WARM), 2))
    put(x, 1.2 * drum(40, WARM, 1.0, 0.7, 0.2, r), 0, WARM)
    for k, note in enumerate((38, 50, 57, 62, 66, 69, 74)):
        put(x, 0.45 * choir(midi(note), WARM, 5.0 - 0.12 * k, r, attack=0.5 + 0.12 * k, release=2.6), 0.15 + 0.12 * k, WARM)
    for k, note in enumerate((62, 66, 69, 74, 78, 81, 86, 90)):
        put(x, 0.32 * glass(midi(note), WARM, 1.0, 1.2), 0.6 + 0.16 * k, WARM, 0.2 + 0.08 * k)
    x = room(x, WARM, 3.0, 0.5, r, 3200)
    return x * smooth(6.5, 4.8, np.arange(len(x)) / WARM)[:, None]


# --- Creatures, apart from their voices ------------------------------------------------------------

@sound("heavy_step", count=4)
def heavy_step(r, i):
    x = np.zeros(int(0.55 * SR))
    t = np.arange(len(x)) / SR
    put(x, 1.5 * drum(47 + 4 * i, SR, 1.0, 0.085, 0.3, r), 0, SR)
    return x + 0.30 * band(len(x), SR, r, 620, 1.1, -3) * hit(t, 0.015, 0.06)


@sound("charge", count=2)
def charge(r, i):
    """A creature gathers itself for something: a warning."""
    t = times(0.8, SR)
    x = 0.8 * moving(len(t), SR, r, lambda s: 260 + 620 * s, 0.6) * smooth(0, 0.55, t) * smooth(0.8, 0.6, t)
    phase = TAU * np.cumsum(105 + 90 * smooth(0, 0.7, t)) / SR
    return x + 0.7 * (np.sin(phase) + 0.3 * np.sin(2 * phase)) * smooth(0, 0.5, t) * smooth(0.8, 0.6, t)


@sound("melt", rate=WARM)
def melt(r, i):
    """A beaten one turns into light."""
    x = np.zeros((int(2.6 * WARM), 2))
    for k in range(16):
        put(x, (0.5 - 0.02 * k) * glass(midi([74, 78, 81, 83, 86, 90, 93, 95][min(k // 2, 7)]), WARM, 1.0, 0.5), 0.09 * k + 0.05 * r.random(), WARM, 0.25 + 0.5 * r.random())
    return room(x, WARM, 2.0, 0.5, r)


@sound("hearts")
def hearts(r, i):
    x = np.zeros(int(1.0 * SR))
    for k, note in enumerate([78, 81, 86]):
        put(x, 0.5 * glass(midi(note), SR, 1.0, 0.35, 0.010), 0.075 * k, SR)
    return room(x, SR, 0.9, 0.16, r)


@sound("magic", count=2)
def magic(r, i):
    """Abilities, and stones that answer."""
    x = np.zeros(int(1.8 * SR))
    for k, note in enumerate([[62, 69, 76, 81, 88], [62, 71, 78, 83, 86]][i]):
        put(x, 0.55 * glass(midi(note), SR, 1.0, 0.6, 0.02), 0.07 * k, SR)
    t = np.arange(len(x)) / SR
    x += 0.22 * moving(len(x), SR, r, lambda s: 900 + 1500 * s, 0.5) * hit(t, 0.25, 0.35)
    return room(x, SR, 1.4, 0.3, r)


# --- Islands, sky and machines ------------------------------------------------------------------------

@sound("tower_use")
def tower_use(r, i):
    x = np.zeros(int(1.8 * SR))
    for k, note in enumerate([50, 57, 62, 69]):
        put(x, 0.6 * glass(midi(note), SR, 1.0, 0.7, 0.03), 0.10 * k, SR)
    put(x, 1.0 * drum(62, SR, 1.0, 0.12), 0, SR)
    return room(x, SR, 1.5, 0.3, r)


@sound("chain_throw")
def chain_throw(r, i):
    x = np.zeros(int(1.5 * SR))
    t = np.arange(len(x)) / SR
    x += 0.8 * moving(len(x), SR, r, lambda s: 400 + 1100 * s, 0.6) * smooth(0, 0.12, t) * np.exp(-t / 0.5)
    for k in range(26):
        s = 0.85 + 0.3 * r.random()
        put(x, 0.30 * (1 - k / 32) * modes(0.12, SR, [(820 * s, 1, 0.018), (1510 * s, 0.6, 0.028), (2390 * s, 0.25, 0.02)], 0.002), 0.045 * k + 0.02 * r.random(), SR)
    put(x, 1.2 * drum(70, SR, 1.0, 0.09), 0, SR)
    return x


@sound("chain_hold")
def chain_hold(r, i):
    x = np.zeros(int(2.4 * SR))
    put(x, 1.6 * drum(44, SR, 1.0, 0.30, 0.3, r), 0, SR)
    put(x, 0.8 * modes(1.5, SR, [(196, 1, 0.30), (415, 0.6, 0.24), (873, 0.3, 0.16), (1490, 0.12, 0.10)], 0.003), 0.01, SR)
    for k in range(10):
        put(x, 0.3 * r.random() * modes(0.1, SR, [(500 + 700 * r.random(), 1, 0.015)], 0.002), 0.1 + 0.5 * r.random(), SR)
    return room(x, SR, 1.8, 0.35, r, 1800)


@sound("island_pull", folder="effects", loop=True, rate=BED, level=-21.0)
def island_pull(r, i):
    n = 6 * BED
    x = 1.2 * band(n, BED, r, 58, 0.6) * wander(n, r, 5, 0.5, 1.0) + 0.55 * band(n, BED, r, 190, 0.8, -2) * wander(n, r, 9, 0.2, 1.0)
    for k in range(26):
        s = 0.6 + 0.8 * r.random()
        put(x, 0.5 * r.random() * modes(0.2, BED, [(230 * s, 1, 0.03), (520 * s, 0.5, 0.018)], 0.004), 6 * r.random(), BED, loop=True)
    return x


@sound("island_arrive", rate=WARM)
def island_arrive(r, i):
    """Stone meets stone, then the chord of home."""
    x = np.zeros((int(5.2 * WARM), 2))
    t = np.arange(len(x)) / WARM
    put(x, 2.0 * drum(38, WARM, 1.0, 0.45, 0.3, r), 0, WARM)
    put(x, 1.0 * drum(52, WARM, 1.0, 0.25, 0.3, r), 0.22, WARM)
    for side in range(2):
        x[:, side] += 0.6 * band(len(x), WARM, r, 210, 1.1, -3) * hit(t, 0.012, 0.42)
    for k in range(26):
        s = 0.6 + r.random()
        put(x, 0.4 * r.random() * modes(0.12, WARM, [(380 * s, 1, 0.02), (820 * s, 0.5, 0.012)], 0.003), 0.1 + 1.3 * r.random() ** 1.5, WARM, 0.1 + 0.8 * r.random())
    for k, note in enumerate([50, 57, 62, 66, 69, 74]):
        put(x, 0.42 * mallet(midi(note), WARM, 1.0, 0.6, 1.8), 0.75 + 0.11 * k, WARM, 0.2 + 0.12 * k)
    return room(x, WARM, 2.6, 0.45, r)


@sound("thunder", count=3, rate=BED, folder="ambience", level=-15.0)
def thunder(r, i):
    long = [5.0, 5.5, 6.0][i]
    n = int(long * BED)
    t = np.arange(n) / BED
    shape = np.zeros(n)
    for k in range(6): # it rolls
        at = 0.05 + (long - 2.4) * (k / 6.0) ** 1.2 + 0.2 * r.random()
        shape += (1.0 - 0.13 * k) * (0.5 + 0.5 * r.random()) * smooth(0, 0.10 + 0.2 * r.random(), t - at) * np.exp(-np.maximum(t - at, 0) / (0.4 + 0.4 * r.random()))
    x = band(n, BED, r, 62, 0.75) * shape * 1.3 + 0.55 * band(n, BED, r, 170, 0.9, -3) * shape ** 1.5
    if i == 0: # close by: the air tears, but softly
        x += 0.5 * band(n, BED, r, 900, 1.2, -3) * hit(t, 0.02, 0.16)
    return x * smooth(long, long - 1.2, t)


@sound("machine_hum", loop=True, rate=BED, level=-24.0)
def machine_hum(r, i):
    n = 4 * BED
    t = np.arange(n) / BED
    x = np.zeros(n)
    for f, a in [(73.5, 1.0), (73.75, 0.8), (110, 0.7), (110.25, 0.5), (147, 0.45), (220, 0.22), (293.5, 0.12), (440, 0.05)]:
        x += a * np.sin(TAU * f * t + 3 * f)
    return x * (0.9 + 0.1 * np.sin(TAU * 2 * t)) + 0.16 * band(n, BED, r, 480, 0.6)


@sound("machine_work", loop=True, rate=BED, level=-23.0)
def machine_work(r, i):
    n = 4 * BED
    x = 0.35 * band(n, BED, r, 300, 0.8, -2) * wander(n, r, 6, 0.4, 1.0)
    for k in range(8): # turning wood and stone
        put(x, 0.9 * modes(0.35, BED, [(98, 1, 0.07), (171, 0.7, 0.05), (322, 0.3, 0.03)], 0.006), k * 0.5, BED, loop=True)
        put(x, 0.35 * modes(0.2, BED, [(248, 1, 0.03), (560, 0.5, 0.018)], 0.004), k * 0.5 + 0.25, BED, loop=True)
    return x


@sound("fire", loop=True, level=-24.0)
def fire(r, i):
    n = 6 * SR
    x = 0.55 * band(n, SR, r, 210, 0.9, -2) * wander(n, r, 16, 0.45, 1.0) + 0.10 * band(n, SR, r, 1300, 0.9) * wander(n, r, 20, 0.2, 1.0)
    for k in range(82): # the wood cracks
        t = times(0.05, SR)
        size = r.random() ** 3
        crack = band(len(t), SR, r, 1100 + 2200 * r.random(), 0.7) * hit(t, 0.0018, 0.003 + 0.007 * size)
        put(x, (0.35 + 2.0 * size) * crack, 6 * r.random(), SR, loop=True)
    return x


@sound("stream", loop=True, level=-23.0)
def stream(r, i):
    n = 6 * SR
    x = 0.32 * band(n, SR, r, 620, 0.9, -2) * wander(n, r, 11, 0.6, 1.0) + 0.10 * band(n, SR, r, 2300, 0.6)
    for k in range(420):
        put(x, (0.05 + 0.33 * r.random() ** 2) * drop(330 + 900 * r.random() ** 1.5, SR, 1.0, 0.012 + 0.035 * r.random(), 0.3 + 0.6 * r.random()), 6 * r.random(), SR, loop=True)
    return x


@sound("deep", loop=True, level=-25.0)
def deep(r, i):
    """Under water: a slow murmur, and air that rises now and then."""
    n = 8 * SR
    x = 0.8 * band(n, SR, r, 95, 0.9, -1) * wander(n, r, 5, 0.6, 1.0) + 0.22 * band(n, SR, r, 260, 0.7, -2) * wander(n, r, 9, 0.3, 1.0)
    for start in (0.9, 3.7, 6.1):
        for k in range(9):
            put(x, (0.10 + 0.16 * r.random()) * drop(210 + 260 * r.random(), SR, 1.0, 0.03 + 0.04 * r.random(), 0.5 + 0.5 * r.random()), start + 0.8 * r.random(), SR, loop=True)
    return x


@sound("waterfall", loop=True, level=-22.0)
def waterfall(r, i):
    n = 6 * SR
    x = 0.7 * band(n, SR, r, 420, 1.0, -1) * wander(n, r, 9, 0.8, 1.0) + 0.30 * band(n, SR, r, 1700, 1.0, -2) * wander(n, r, 13, 0.75, 1.0)
    x += 0.5 * band(n, SR, r, 110, 0.6) * wander(n, r, 7, 0.6, 1.0)
    return x


@sound("glide_wind", loop=True, level=-23.0)
def glide_wind(r, i):
    n = 5 * SR
    x = 0.8 * moving(n, SR, r, lambda s: 520 + 170 * np.sin(TAU * s / 5) + 80 * np.sin(TAU * 3 * s / 5), 0.75, True) * wander(n, r, 7, 0.6, 1.0)
    return x + 0.20 * band(n, SR, r, 1700, 0.8, -2) * wander(n, r, 9, 0.4, 1.0)


# --- The air around ---------------------------------------------------------------------------------------

def both(make, r, shared=0.45):
    """The same kind of noise at the left and the right, partly the same."""
    middle = make()
    return np.stack([make() * (1 - shared) + middle * shared for _ in range(2)], axis=1)


@sound("air_day", folder="ambience", loop=True, rate=WARM)
def air_day(r, i):
    n = 8 * WARM
    x = both(lambda: 0.8 * band(n, WARM, r, 330, 0.9, -2) * wander(n, r, 6, 0.55, 1.0), r)
    return x + both(lambda: 0.16 * band(n, WARM, r, 2500, 0.7, -2) * wander(n, r, 8, 0.25, 1.0), r, 0.2) # leaves


@sound("air_night", folder="ambience", loop=True, rate=WARM)
def air_night(r, i):
    """Soft air and insects that sing far away."""
    n = 8 * WARM
    x = both(lambda: 0.40 * band(n, WARM, r, 240, 0.8, -2) * wander(n, r, 5, 0.6, 1.0), r)
    for f, a, pan, every, beats in [(3480, 0.12, 0.2, 0.8, 3), (3920, 0.085, 0.8, 1.0, 4), (3150, 0.075, 0.55, 1.6, 5)]:
        song = times(0.032, WARM)
        note = np.sin(TAU * f * song) * np.sin(np.pi * song / 0.032) ** 2
        for k in range(int(round(8 / every))):
            far = 0.55 + 0.45 * np.sin(TAU * k * every / 8 * 2 + pan * 5)
            for b in range(beats):
                put(x, a * far * note, k * every + 0.052 * b + pan * 0.3, WARM, pan, loop=True)
    return x


@sound("rain", folder="ambience", loop=True)
def rain(r, i):
    n = 7 * SR
    x = both(lambda: 0.42 * band(n, SR, r, 2100, 1.0, -3) * wander(n, r, 9, 0.8, 1.0) + 0.25 * band(n, SR, r, 480, 0.9), r, 0.25)
    for k in range(480): # single drops on leaves and stone
        put(x, (0.05 + 0.32 * r.random() ** 2) * drop(700 + 1900 * r.random(), SR, 1.0, 0.004 + 0.012 * r.random(), 0.2), 7 * r.random(), SR, r.random(), loop=True)
    return x


@sound("air_storm", folder="ambience", loop=True, rate=WARM)
def air_storm(r, i):
    n = 8 * WARM
    x = both(lambda: 0.9 * band(n, WARM, r, 240, 1.0, -2) * wander(n, r, 9, 0.4, 1.0), r)
    for side in range(2): # it sings around the edges
        turn = side * 2.0
        x[:, side] += 0.38 * moving(n, WARM, r, lambda s: 430 + 110 * np.sin(TAU * 2 * s / 8 + turn) + 50 * np.sin(TAU * 5 * s / 8), 0.16, True, 1024) * wander(n, r, 6, 0.1, 1.0)
    return x


@sound("air_high", folder="ambience", loop=True, rate=WARM)
def air_high(r, i):
    """The empty air at the edge of an island: thin and wide."""
    n = 8 * WARM
    x = both(lambda: 0.6 * band(n, WARM, r, 540, 0.8, -1) * wander(n, r, 5, 0.45, 1.0), r, 0.3)
    for side in range(2):
        x[:, side] += 0.30 * moving(n, WARM, r, lambda s: 760 + 120 * np.sin(TAU * s / 8 + side * 2.4), 0.13, True, 1024) * wander(n, r, 4, 0.0, 1.0)
    return x


@sound("bird", folder="ambience", count=7, level=-18.0)
def bird(r, i):
    """Something between a bird and a small flute."""
    x = np.zeros(int(1.7 * SR))
    songs = [[(0, 1760, 1975, 0.12), (0.20, 2217, 2093, 0.14), (0.42, 1760, 1661, 0.20)], [(0, 2349, 2637, 0.08), (0.12, 2349, 2637, 0.08), (0.24, 2349, 2793, 0.10), (0.42, 2093, 1976, 0.22)],
            [(0, 1480, 1320, 0.26), (0.36, 1320, 1480, 0.30)], [(0, 2637, 2960, 0.06), (0.085, 2793, 3136, 0.06), (0.17, 2960, 3322, 0.06), (0.255, 2793, 2489, 0.16)],
            [(0, 1174, 1174, 0.24), (0.32, 1174, 1047, 0.34)], [(0, 1976, 2349, 0.16), (0.26, 2349, 1976, 0.16), (0.52, 1976, 2489, 0.24)], [(0, 1568, 1760, 0.10), (0.15, 1760, 2093, 0.10), (0.30, 2093, 1760, 0.26)]]
    for at, f, g, long in songs[i]:
        t = times(long, SR)
        shake = 1.0 + 0.012 * np.sin(TAU * 24 * t) * smooth(0.06, 0.16, t)
        phase = TAU * np.cumsum((f + (g - f) * smooth(0, long, t)) * shake) / SR
        put(x, (np.sin(phase) + 0.10 * np.sin(2 * phase)) * swell(t, long, min(0.025, long * 0.4), long * 0.55), at, SR)
    return room(x, SR, 1.6, 0.45, r, 3500)


@sound("night_call", folder="ambience", count=3, level=-18.0, rate=WARM)
def night_call(r, i):
    x = np.zeros(int(2.6 * WARM))
    for at, note, long in [[(0, 64, 0.32), (0.5, 62, 0.7)], [(0, 69, 0.22), (0.30, 69, 0.22), (0.62, 66, 0.6)], [(0, 57, 0.9)]][i]:
        put(x, flute(midi(note), WARM, long, r, 0.8, 0.05, 0.06), at, WARM)
    return room(x, WARM, 2.0, 0.6, r, 1500)


# --- Interface ---------------------------------------------------------------------------------------------

@sound("ui_hover", folder="interface")
def ui_hover(r, i):
    x = mallet(midi(81), SR, 1.0, 1.0, 0.10)[:int(0.10 * SR)]
    return x * smooth(0.10, 0.03, np.arange(len(x)) / SR)


@sound("ui_click", folder="interface")
def ui_click(r, i):
    x = np.zeros(int(0.22 * SR))
    put(x, 0.7 * mallet(midi(74), SR, 1.0, 0.7, 0.18)[:int(0.2 * SR)], 0, SR)
    put(x, 0.5 * modes(0.05, SR, [(410, 1, 0.012), (930, 0.4, 0.007)], 0.002), 0, SR)
    return x * smooth(0.22, 0.12, np.arange(len(x)) / SR)


@sound("ui_slot", folder="interface")
def ui_slot(r, i):
    return modes(0.12, SR, [(587, 1, 0.022), (1180, 0.3, 0.010), (240, 0.6, 0.016)], 0.003)


@sound("ui_open", folder="interface")
def ui_open(r, i):
    x = np.zeros(int(0.7 * SR))
    put(x, 0.55 * mallet(midi(69), SR, 1.0, 0.8, 0.5), 0, SR)
    put(x, 0.60 * mallet(midi(74), SR, 1.0, 0.8, 0.5), 0.07, SR)
    t = np.arange(len(x)) / SR
    return x + 0.06 * moving(len(x), SR, r, lambda s: 700 + 1900 * s, 0.6) * swell(t, 0.32, 0.12, 0.2) * (t < 0.32)


@sound("ui_close", folder="interface")
def ui_close(r, i):
    x = np.zeros(int(0.6 * SR))
    put(x, 0.55 * mallet(midi(74), SR, 1.0, 0.8, 0.4), 0, SR)
    put(x, 0.55 * mallet(midi(69), SR, 1.0, 0.8, 0.45), 0.07, SR)
    return x


@sound("ui_refuse", folder="interface")
def ui_refuse(r, i):
    """Not possible: two dull low notes, not a buzzer."""
    x = np.zeros(int(0.5 * SR))
    put(x, 0.8 * mallet(midi(54), SR, 1.0, 1.0, 0.16), 0, SR)
    put(x, 0.8 * mallet(midi(50), SR, 1.0, 1.0, 0.22), 0.11, SR)
    return x


@sound("ui_note", folder="interface")
def ui_note(r, i):
    """A message appears that matters a little."""
    x = np.zeros(int(0.9 * SR))
    put(x, 0.5 * glass(midi(78), SR, 1.0, 0.35), 0, SR)
    put(x, 0.4 * glass(midi(81), SR, 1.0, 0.4), 0.10, SR)
    return room(x, SR, 0.8, 0.12, r)


def fanfare(notes, long, r, chord=(), instrument=mallet, wet=0.4):
    """[(note, second, strength), ...] in a warm room, with a chord below."""
    x = np.zeros((int(long * WARM), 2))
    for k, (note, at, power) in enumerate(notes):
        put(x, power * instrument(midi(note), WARM, 1.0), at, WARM, 0.3 + 0.4 * ((k * 0.382) % 1.0))
    for note in chord:
        put(x, 0.13 * pad(midi(note), WARM, long, r, 0.5, long * 0.6, 900), 0.0, WARM)
    return room(x, WARM, 1.9, wet, r)


@sound("level_up", folder="interface", rate=WARM)
def level_up(r, i):
    notes = [(62, 0, 0.5), (66, 0.11, 0.5), (69, 0.22, 0.55), (74, 0.33, 0.6), (76, 0.50, 0.5), (81, 0.66, 0.6), (86, 0.66, 0.3)]
    return fanfare(notes, 3.4, r, (50, 57, 66, 69))


@sound("knowledge", folder="interface", rate=WARM)
def knowledge(r, i):
    return fanfare([(76, 0, 0.5), (81, 0.12, 0.5), (83, 0.26, 0.45), (88, 0.42, 0.4)], 2.8, r, (57, 64), glass)


@sound("quest_done", folder="interface", rate=WARM)
def quest_done(r, i):
    return fanfare([(57, 0, 0.5), (62, 0.14, 0.5), (66, 0.28, 0.5), (69, 0.46, 0.55), (74, 0.46, 0.5), (71, 0.78, 0.4), (78, 0.92, 0.5)], 3.4, r, (50, 57, 62))


@sound("new_friend", folder="interface", rate=WARM)
def new_friend(r, i):
    return fanfare([(66, 0, 0.5), (69, 0.16, 0.5), (74, 0.32, 0.55), (71, 0.56, 0.4), (74, 0.70, 0.45), (78, 0.90, 0.55)], 3.6, r, (43, 50, 59, 62), pluck)


@sound("discovery", folder="interface", rate=WARM)
def discovery(r, i):
    x = fanfare([(57, 0.1, 0.45), (64, 0.45, 0.45), (69, 0.8, 0.45), (73, 1.2, 0.4)], 4.6, r, (45, 52, 57, 61, 64), pluck, 0.6)
    return x


@sound("fragment", folder="interface", rate=WARM)
def fragment(r, i):
    """Something of the old world wakes: the Skyheart, a calmed guardian."""
    x = fanfare([(50, 0, 0.6), (62, 0.25, 0.4), (69, 0.5, 0.45), (74, 0.75, 0.45), (78, 1.0, 0.45), (81, 1.3, 0.4), (86, 1.7, 0.35)], 5.4, r, (38, 45, 54, 57, 62), glass, 0.7)
    return x


# --- Music -----------------------------------------------------------------------------------------------------
# A track is a bed of chords that repeats and a few melodies that sound.gd plays over it now and then, on the beat.
# The notes of a track all fit together, so any melody goes with any chord. Beds are circles without a seam.

def bed(r, bar, bars, chords, bright, attack, release, level=0.5, tilt=1.35):
    """`chords`: [(first bar, bars, notes), ...]"""
    x = np.zeros((int(round(bar * bars * BED)), 2))
    for first, count, notes in chords:
        for k, note in enumerate(notes):
            part = pad(midi(note), BED, count * bar + release * 0.7, r, attack, release, bright, 5, tilt)
            put(x, level * (1.0 if k else 1.25) * part, first * bar, BED, loop=True)
    return x


def play(x, notes, beat, instrument, sr, power, loop, r, spread=0.5, late=0.012, **more):
    """[(beat, note, strength), ...], each a little early or late, as a hand would."""
    for at, note, strength in notes:
        put(x, power * strength * instrument(midi(note), sr, 1.0, **more), max(at * beat + late * (r.random() - 0.3), 0), sr, 0.5 + spread * (r.random() - 0.5), loop)


@sound("music_day", folder="music", loop=True, rate=BED)
def music_day(r, i):
    beat = 0.875
    x = bed(r, beat * 4, 8, [(0, 2, (38, 45, 54, 57, 64)), (2, 2, (43, 50, 57, 59, 66)), (4, 2, (47, 54, 57, 62)), (6, 2, (45, 52, 57, 62, 64))], 850, 1.8, 3.0)
    walk = []
    for bar, notes in enumerate([(50, 57, 64, 66), (57, 64, 69, 66), (43, 57, 62, 66), (59, 62, 66, 62), (47, 57, 62, 66), (54, 62, 66, 69), (45, 57, 62, 64), (57, 64, 69, 64)]):
        for k, note in enumerate(notes):
            if (bar, k) not in [(1, 3), (3, 2), (5, 3), (7, 3)]: # it breathes
                walk.append((bar * 4 + k, note, 0.75 if k else 1.0))
    play(x, walk, beat, pluck, BED, 0.20, True, r, 0.5, bright=0.3)
    return room(x, BED, 2.4, 0.35, r, 2200, loop=True)


@sound("music_night", folder="music", loop=True, rate=BED)
def music_night(r, i):
    beat = 1.0
    x = bed(r, 4.0, 8, [(0, 2, (35, 47, 54, 57, 62)), (2, 2, (43, 50, 59, 62, 66)), (4, 2, (40, 47, 55, 62, 66)), (6, 2, (45, 52, 57, 61, 64))], 560, 2.6, 4.0, tilt=1.5)
    play(x, [(2, 74, 0.7), (6.5, 78, 0.5), (11, 71, 0.7), (18, 76, 0.6), (22.5, 74, 0.5), (27, 69, 0.7)], beat, glass, BED, 0.16, True, r, 0.8, long=1.6)
    return room(x, BED, 3.2, 0.5, r, 1600, loop=True)


@sound("music_explore", folder="music", loop=True, rate=BED)
def music_explore(r, i):
    beat = 0.75
    x = bed(r, 3.0, 8, [(0, 2, (45, 52, 59, 61, 64)), (2, 2, (38, 50, 57, 61, 64)), (4, 2, (42, 54, 57, 61, 64)), (6, 2, (40, 52, 57, 59, 64))], 1000, 1.4, 2.4)
    walk = []
    for bar, notes in enumerate([(57, 64, 69, 71, 73, 71, 69, 64), (57, 64, 69, 71, 76, 71, 69, 64), (50, 57, 66, 69, 73, 69, 66, 57), (50, 57, 66, 69, 76, 73, 69, 66),
            (54, 61, 64, 69, 73, 69, 64, 61), (54, 61, 64, 69, 71, 69, 64, 61), (52, 59, 64, 69, 71, 69, 64, 59), (52, 59, 64, 66, 71, 66, 64, 59)]):
        for k, note in enumerate(notes):
            walk.append((bar * 4 + k * 0.5, note, [1.0, 0.5, 0.65, 0.5, 0.8, 0.5, 0.6, 0.45][k]))
    play(x, walk, beat, pluck, BED, 0.17, True, r, 0.7, bright=0.45, long=0.8)
    return room(x, BED, 2.2, 0.35, r, 2400, loop=True)


@sound("music_danger", folder="music", loop=True, rate=BED)
def music_danger(r, i):
    """Alert, not frightening: wood, a low drum and dark strings."""
    beat = 0.6
    x = bed(r, 2.4, 8, [(0, 2, (40, 47, 52, 55)), (2, 2, (36, 48, 52, 55)), (4, 2, (40, 47, 52, 57)), (6, 2, (38, 50, 54, 57))], 620, 0.5, 1.2, 0.42)
    roots = [40, 40, 36, 36, 40, 40, 38, 38]
    for bar, root in enumerate(roots):
        for k, step in enumerate([0, 12, 19, 12, 0, 12, 22 if bar % 2 else 19, 12]):
            play(x, [(bar * 4 + k * 0.5, root + 12 + step, [1.0, 0.4, 0.55, 0.4, 0.8, 0.4, 0.55, 0.45][k])], beat, mallet, BED, 0.26, True, r, 0.5, 0.006, soft=0.55, long=0.45)
        for at, power in [(0, 1.0), (1.5, 0.45), (2, 0.65), (3.5, 0.35 if bar % 2 else 0.0)]:
            if power > 0:
                put(x, power * drum(58, BED, 0.62, 0.17, 0.12, r), (bar * 4 + at) * beat, BED, 0.5, True)
    return room(x, BED, 1.4, 0.22, r, 1800, loop=True)


@sound("music_guardian", folder="music", loop=True, rate=BED)
def music_guardian(r, i):
    """Old, large and sad. It has to be calmed, not beaten."""
    beat = 0.8
    x = bed(r, 3.2, 8, [(0, 2, (35, 42, 47, 50)), (2, 2, (31, 43, 50, 55)), (4, 2, (28, 40, 47, 55)), (6, 2, (30, 42, 49, 54))], 480, 0.9, 2.0, 0.5)
    for first, notes in [(0, (59, 66)), (2, (59, 67)), (4, (59, 64)), (6, (57, 61))]:
        for note in notes:
            put(x, 0.55 * choir(midi(note), BED, 7.4, r), first * 3.2, BED, loop=True)
    for bar in range(8):
        for at, power in [(0, 1.0), (2.5, 0.45), (3, 0.6)]:
            put(x, power * drum(47, BED, 0.75, 0.32, 0.10, r), (bar * 4 + at) * beat, BED, 0.5, True)
    play(x, [(4, 71, 0.8), (12, 74, 0.8), (20, 71, 0.8), (28, 66, 0.8)], beat, glass, BED, 0.14, True, r, 0.7, long=1.8)
    return room(x, BED, 3.0, 0.4, r, 1500, loop=True)


@sound("music_boss", folder="music", loop=True, rate=BED)
def music_boss(r, i):
    """A fight with something larger than you: large drums in threes and twos, a driven low string, voices above it."""
    beat = 0.44
    bar = beat * 4
    x = bed(r, bar, 16, [(0, 4, (38, 45, 50, 53)), (4, 2, (34, 46, 50, 53)), (6, 2, (36, 48, 52, 55)), (8, 4, (38, 45, 50, 57)), (12, 2, (31, 43, 50, 58)), (14, 2, (33, 45, 49, 57))], 700, 0.35, 1.0, 0.42)
    roots = [38, 38, 38, 38, 34, 34, 36, 36, 38, 38, 38, 38, 31, 31, 33, 33]
    for n, root in enumerate(roots):
        for k, step in enumerate([0, 0, 12, 0, 0, 12, 0, 7]): # accents on 1, 2+, 4: three, three, two
            play(x, [(n * 4 + k * 0.5, root + 12 + step, 1.0 if k in (0, 3, 6) else 0.5)], beat, pluck, BED, 0.30, True, r, 0.3, 0.006, bright=0.6, long=0.35)
        for at, power in [(0, 1.0), (1.5, 0.75), (3, 0.85), (3.5, 0.45 if n % 2 else 0.0)]:
            if power > 0:
                put(x, power * drum(50, BED, 0.95, 0.24, 0.16, r), (n * 4 + at) * beat, BED, 0.5, True)
        for at in (1, 2.5, 3.5): # small skins to both sides
            put(x, 0.34 * drum(118, BED, 0.7, 0.07, 0.3, r), (n * 4 + at) * beat, BED, 0.25 if at < 2 else 0.75, True)
    for first, notes in [(0, (62, 69)), (4, (62, 65)), (6, (60, 67)), (8, (65, 69)), (12, (62, 67)), (14, (61, 69))]:
        for note in notes:
            put(x, 0.42 * choir(midi(note), BED, bar * (4 if first in (0, 8) else 2) + 0.5, r, attack=0.5, release=1.1), first * bar, BED, loop=True)
    theme = [(32, 74, 1.0), (35, 72, 0.7), (36, 69, 0.9), (40, 74, 1.0), (43, 77, 0.8), (44, 76, 0.9), (48, 74, 0.9), (52, 70, 0.9), (56, 73, 1.0), (60, 69, 0.9)]
    play(x, theme, beat, mallet, BED, 0.30, True, r, 0.5, 0.008, soft=0.35, long=1.4)
    return room(x, BED, 1.6, 0.24, r, 1900, loop=True)


def melody(r, beat, notes, instrument, seconds, wet=0.45, second=None, **more):
    x = np.zeros((int(seconds * BED), 2))
    play(x, notes, beat, instrument, BED, 0.6, False, r, 0.35, 0.015, **more)
    if second:
        play(x, second, beat, pluck, BED, 0.32, False, r, 0.8, 0.015)
    x = room(x, BED, 2.4, wet, r, 2600)
    return x * smooth(seconds, seconds - 1.2, np.arange(len(x)) / BED)[:, None]


@sound("phrase_day", folder="music", count=4, rate=BED, level=LEVEL["phrase"])
def phrase_day(r, i):
    songs = [[(0, 78, 0.8), (1, 76, 0.7), (1.5, 74, 0.7), (3, 69, 0.8), (4, 71, 0.6), (5, 74, 0.8)], [(0, 69, 0.7), (0.5, 71, 0.6), (1, 74, 0.8), (2.5, 76, 0.7), (3, 78, 0.8), (5, 76, 0.6), (5.5, 74, 0.7)],
            [(0, 81, 0.7), (1.5, 78, 0.7), (2, 76, 0.7), (3, 78, 0.6), (4.5, 74, 0.8)], [(0, 74, 0.8), (1, 71, 0.6), (2, 69, 0.7), (3, 66, 0.7), (3.5, 69, 0.6), (5, 71, 0.8)]]
    return melody(r, 0.875, songs[i], mallet, 6.9, soft=0.75, long=1.5)


@sound("phrase_night", folder="music", count=3, rate=BED, level=LEVEL["phrase"] - 1)
def phrase_night(r, i):
    songs = [[(0, 74, 0.8), (1.5, 71, 0.7), (3, 69, 0.7), (4.5, 66, 0.8)], [(0, 66, 0.7), (1, 71, 0.7), (2, 74, 0.8), (4, 73, 0.6), (5, 71, 0.7)], [(0, 78, 0.6), (2, 74, 0.7), (3, 71, 0.6), (5, 74, 0.7)]]
    return melody(r, 1.0, songs[i], [glass, pluck, glass][i], 7.4, 0.6)


@sound("phrase_explore", folder="music", count=4, rate=BED, level=LEVEL["phrase"])
def phrase_explore(r, i):
    if i < 2: # a pipe from far away
        songs = [[(0, 69, 1.4), (2, 71, 0.9), (3, 73, 1.9), (5.5, 71, 0.9), (6.5, 69, 2.0)], [(0, 76, 1.9), (2.5, 73, 0.9), (3.5, 71, 1.4), (5.5, 73, 0.5), (6, 69, 2.4)]]
        x = np.zeros((int(8.2 * BED), 2))
        for at, note, long in songs[i]:
            put(x, 0.5 * flute(midi(note), BED, long * 0.75 + 0.2, r, 1.0, 0.07), at * 0.75, BED, 0.42)
        x = room(x, BED, 2.8, 0.7, r, 2400)
        return x * smooth(8.2, 7.0, np.arange(len(x)) / BED)[:, None]
    songs = [[(0, 73, 0.7), (0.5, 76, 0.7), (1.5, 81, 0.8), (3, 78, 0.6), (3.5, 76, 0.7), (5, 73, 0.8)], [(0, 81, 0.7), (1, 76, 0.7), (1.5, 78, 0.6), (3, 73, 0.8), (4, 71, 0.6), (4.5, 69, 0.7), (6, 76, 0.7)]]
    return melody(r, 0.75, songs[i - 2], mallet, 6.8, soft=0.6, long=1.3)


@sound("phrase_guardian", folder="music", count=2, rate=BED, level=LEVEL["phrase"])
def phrase_guardian(r, i):
    x = np.zeros((int(8.0 * BED), 2))
    for at, note, long in [[(0, 54, 2.6), (3, 57, 0.9), (4, 59, 3.4)], [(0, 59, 1.6), (2, 57, 1.6), (4, 54, 3.4)]][i]:
        put(x, 0.8 * choir(midi(note), BED, long * 0.8 + 0.5, r, ((430, 90, 1.0), (820, 130, 0.5), (2300, 250, 0.08)), 0.25, 0.7), at * 0.8, BED)
    x = room(x, BED, 3.0, 0.6, r, 1700)
    return x * smooth(8.0, 6.8, np.arange(len(x)) / BED)[:, None]


# --- Voices of the creatures --------------------------------------------------------------------------------------

CALLS = ["idle", "angry", "hurt", "happy"]
## How each kind of throat speaks: how high it is for its size, its mouth, and what it says when it is at ease:
## [(seconds, pause after it, [(share of the time, pitch), ...], strength), ...]
KINDS = {
    "hum": { "high": 0.55, "mouth": [(330, 110, 1.0), (760, 160, 0.35), (2100, 300, 0.05)], "tilt": 1.15, "breath": 0.05, "shake": 0.012,
        "idle": [(0.75, 0.0, [(0, 0.92), (0.35, 1.06), (1, 0.84)], 1.0)] },
    "coo": { "high": 1.25, "mouth": [(560, 170, 1.0), (1250, 260, 0.20)], "tilt": 1.9, "breath": 0.06, "shake": 0.015,
        "idle": [(0.22, 0.05, [(0, 0.95), (1, 1.05)], 0.7), (0.46, 0.0, [(0, 1.12), (0.4, 1.18), (1, 0.94)], 1.0)] },
    "trill": { "high": 1.9, "mouth": [(1100, 380, 1.0), (2300, 420, 0.3)], "tilt": 1.6, "breath": 0.04, "shake": 0.05, "rate": 17.0,
        "idle": [(0.34, 0.06, [(0, 0.96), (1, 1.12)], 0.9), (0.20, 0.0, [(0, 1.16), (1, 1.02)], 0.7)] },
    "chirp": { "high": 1.75, "mouth": [((900, 1700), 340, 1.0), (2700, 450, 0.25)], "tilt": 1.4, "breath": 0.04, "shake": 0.0,
        "idle": [(0.11, 0.05, [(0, 0.85), (0.6, 1.25), (1, 1.15)], 0.9), (0.15, 0.0, [(0, 1.0), (0.5, 1.36), (1, 1.05)], 1.0)] },
    "bark": { "high": 0.85, "mouth": [((480, 880), 170, 1.0), (1500, 240, 0.4), (2600, 320, 0.1)], "tilt": 1.0, "breath": 0.09, "shake": 0.0,
        "idle": [(0.13, 0.09, [(0, 0.9), (0.3, 1.15), (1, 0.8)], 0.8), (0.17, 0.0, [(0, 0.95), (0.3, 1.2), (1, 0.75)], 1.0)] },
    "song": { "high": 0.95, "mouth": [((420, 620), 160, 1.0), (1300, 260, 0.15)], "tilt": 1.8, "breath": 0.03, "shake": 0.02,
        "idle": [(1.25, 0.0, [(0, 0.80), (0.45, 1.2), (0.7, 1.12), (1, 0.9)], 1.0)] },
    "growl": { "high": 0.50, "mouth": [((420, 620), 150, 1.0), (1150, 220, 0.45), (2300, 340, 0.12)], "tilt": 0.95, "breath": 0.10, "shake": 0.0, "rough": 0.45,
        "idle": [(0.62, 0.0, [(0, 0.9), (0.4, 1.02), (1, 0.8)], 1.0)] },
    "click": { "high": 1.2, "mouth": [((800, 1300), 260, 1.0), (2200, 400, 0.4)], "tilt": 1.0, "breath": 0.10, "shake": 0.0, "rough": 0.25, "growl": 44.0,
        "idle": [(0.045, 0.045, [(0, 1.1), (1, 0.8)], 0.8), (0.045, 0.045, [(0, 1.15), (1, 0.8)], 0.9), (0.045, 0.045, [(0, 1.2), (1, 0.85)], 1.0), (0.10, 0.0, [(0, 1.1), (1, 0.75)], 0.8)] },
    "cry": { "high": 1.55, "mouth": [((900, 1500), 260, 1.0), (2400, 400, 0.35)], "tilt": 1.35, "breath": 0.08, "shake": 0.02, "rough": 0.12,
        "idle": [(0.52, 0.0, [(0, 0.95), (0.18, 1.25), (1, 0.82)], 1.0)] },
    "rumble": { "high": 0.42, "mouth": [(210, 90, 1.0), (520, 140, 0.4), (1300, 260, 0.08)], "tilt": 1.0, "breath": 0.10, "shake": 0.0, "rough": 0.40, "growl": 21.0,
        "idle": [(1.05, 0.0, [(0, 0.85), (0.4, 1.04), (1, 0.78)], 1.0)] },
}
## A temper makes them quicker or slower and higher or lower.
TEMPERS = { "Gentle": (0.95, 1.0), "Curious": (1.1, 1.06), "Shy": (1.05, 1.08), "Friendly": (1.1, 1.0), "Proud": (0.95, 1.0), "Playful": (1.2, 1.05), "Dreamy": (0.8, 1.0),
    "Calm": (0.85, 0.96), "Wise": (0.8, 0.94), "Fierce": (1.1, 0.96), "Grumpy": (1.0, 0.92), "Cunning": (1.05, 1.0), "Patient": (0.85, 0.96), "Stubborn": (0.95, 0.94),
    "Wild": (1.0, 1.0), "Hungry": (0.95, 0.95), "Ancient": (0.75, 0.92), "Nervous": (1.35, 1.08), "Slow to anger": (0.75, 0.94) }


def voice_rate(about):
    return SR if KINDS[about["kind"]]["high"] > 1.0 else WARM


def voice(species, about, call, r):
    kind = KINDS[about["kind"]]
    sr = voice_rate(about)
    quick, high = TEMPERS.get(species["temper"], (1.0, 1.0))
    tall = species["size"][1] * 0.6 + species["size"][0] * 1.2 # a wide body sounds as large as a tall one
    pitch = float(about.get("pitch", 300.0 * (1.9 / tall) ** 0.85 * kind["high"] * high))
    throat = (1.9 / tall) ** 0.35
    rough = float(about.get("rough", kind.get("rough", 0.0)))
    breath, tilt, parts = kind["breath"], kind["tilt"], kind["idle"]
    if call == "angry":
        rough, breath, tilt, pitch, quick = min(rough + 0.38, 0.95), breath + 0.05, tilt - 0.15, pitch * (0.86 if species.get("hostile") else 1.12), quick * 1.05
        if species.get("hostile"):
            parts = [(max(sum(p[0] for p in parts), 0.55) * 1.15, 0.0, [(0, 0.85), (0.25, 1.15), (0.7, 1.05), (1, 0.75)], 1.0)]
        else: # frightened: short and twice
            parts = [(0.16, 0.06, [(0, 1.0), (0.3, 1.35), (1, 1.0)], 1.0), (0.24, 0.0, [(0, 1.05), (0.3, 1.45), (1, 0.9)], 1.0)]
    elif call == "hurt":
        rough, quick = min(rough + 0.15, 0.8), 1.0
        parts = [(0.26 if pitch > 160 else 0.38, 0.0, [(0, 1.25), (0.2, 1.45), (1, 0.75)], 1.0)]
    elif call == "happy":
        rough, pitch, quick = rough * 0.35, pitch * 1.14, quick * 1.12
        parts = [(0.13, 0.05, [(0, 0.9), (1, 1.12)], 0.8), (0.13, 0.05, [(0, 1.0), (1, 1.25)], 0.9), (0.30, 0.0, [(0, 1.1), (0.5, 1.4), (1, 1.18)], 1.0)] if pitch > 170 else \
            [(0.26, 0.07, [(0, 0.9), (1, 1.12)], 0.8), (0.48, 0.0, [(0, 1.02), (0.5, 1.32), (1, 1.1)], 1.0)]
    mouth = [((m[0] * throat, m[1] * throat) if isinstance(m, tuple) else m * throat, w * throat, a) for m, w, a in kind["mouth"]]
    x = np.zeros(int((sum(p[0] + p[1] for p in parts) / quick + 0.22) * sr))
    at = 0.0
    for long, pause, way, strength in parts:
        part = syllable(sr, r, long / quick, [(u, p * pitch) for u, p in way], mouth, tilt, rough, kind.get("growl", 28.0), breath,
            kind["shake"] * (0.6 if call == "hurt" else 1.0), kind.get("rate", 5.5), min(0.04, long * 0.25), min(0.16, long * 0.6))
        put(x, strength * part / (np.abs(part).max() + 1e-9), at, sr)
        at += (long + pause) / quick
    if about.get("shine"): # crystals and lanterns sing along
        put(x, float(about["shine"]) * glass(pitch * 4.0 if pitch < 300 else pitch * 2.0, sr, 1.0, 0.25), 0.02, sr)
    return room(x, sr, 0.45, 0.12, r)


def add_voices():
    data = json.loads((ROOT / "data" / "sounds.json").read_text(encoding="utf-8"))["voices"]
    for species in json.loads((ROOT / "data" / "species.json").read_text(encoding="utf-8")):
        if species["id"] not in data:
            print("No voice for", species["id"], "in data/sounds.json")
            continue
        for call in CALLS:
            make = lambda r, i, s=species, c=call: voice(s, data[s["id"]], c, r)
            SOUNDS[f"voice_{species['id']}_{call}"] = ("voices", make, 0, voice_rate(data[species["id"]]), False, LEVEL["voices"])
    for id in json.loads((ROOT / "data" / "bosses.json").read_text(encoding="utf-8"))["bosses"]:
        if id in data: # as large as a house and never friendly
            for call in CALLS:
                make = lambda r, i, s={ "id": id, "size": [3.0, 4.0], "temper": "Fierce", "hostile": True }, c=call: voice(s, data[s["id"]], c, r)
                SOUNDS[f"voice_{id}_{call}"] = ("voices", make, 0, voice_rate(data[id]), False, LEVEL["voices"] + 1)


add_voices() # here, so that the helper processes know them too


# --- Making and measuring ----------------------------------------------------------------------------------------------

def make(name):
    folder, function, number, rate, loop, level = SOUNDS[name]
    x = function(rng_for(name), number)
    if not loop:
        x = trim(x, rate)
    x = finish(x, rate, loop, level)
    (OUT / folder).mkdir(parents=True, exist_ok=True)
    write_wav(OUT / folder / f"{name}.wav", x, rate, loop)
    return name


def read(path):
    with wave.open(str(path)) as file:
        x = np.frombuffer(file.readframes(file.getnframes()), "<i2").astype(float) / 32767.0
        return (x.reshape(-1, 2) if file.getnchannels() == 2 else x), file.getframerate()


def measure(path):
    """Peak, loudness, what is wrong with it."""
    x, sr = read(path)
    loop = SOUNDS[path.stem][4] if path.stem in SOUNDS else False
    peak = 20 * np.log10(np.abs(x).max() + 1e-9)
    mono = x if x.ndim == 1 else x.mean(axis=1)
    power = np.abs(np.fft.rfft(mono)) ** 2
    f = np.fft.rfftfreq(len(mono), 1 / sr)
    middle = float(np.sum(power * f) / np.sum(power))
    sharp = 10 * np.log10(np.sum(power[f > 5000]) / np.sum(power) + 1e-9)
    trouble = []
    if peak > -0.5:
        trouble.append("clips")
    steps = np.abs(np.diff(x, axis=0))
    if loop:
        seam = np.abs(x[0] - x[-1]).max()
        if seam > np.percentile(steps, 99.9) * 1.5 + 1e-4:
            trouble.append("seam %.3f" % seam)
    elif np.abs(x[0]).max() > 0.01 or np.abs(x[-1]).max() > 0.004:
        trouble.append("starts or ends with a click")
    if abs(np.mean(x)) > 0.004:
        trouble.append("not centred")
    return { "seconds": len(x) / sr, "rate": sr, "channels": x.ndim, "peak": peak, "whole": loudness(x, sr), "moment": loudness(x, sr, 0.06) if len(x) > 0.06 * sr else loudness(x, sr),
        "middle": middle, "sharp": sharp, "trouble": ", ".join(trouble), "bytes": path.stat().st_size }


def check(names):
    total, bad = 0, 0
    print("%-34s %7s %6s %7s %7s %7s %8s %7s" % ("file", "seconds", "kHz", "peak", "whole", "moment", "middle", ">5kHz"))
    for path in sorted(OUT.rglob("*.wav")):
        if names and not path.stem.startswith(tuple(names)):
            continue
        m = measure(path)
        total += m["bytes"]
        bad += m["trouble"] != ""
        print("%-34s %7.2f %4.0fx%d %7.1f %7.1f %7.1f %6.0fHz %6.0fdB %s" % (path.stem, m["seconds"], m["rate"] / 1000, m["channels"], m["peak"], m["whole"], m["moment"], m["middle"], m["sharp"], m["trouble"]))
    print("%.1f MB, %d with a problem" % (total / 1e6, bad))
    return bad


def pictures(folder, names):
    """Several files on one sheet: the wave above, and below how strong each frequency is over time (50 Hz to 8 kHz)."""
    from PIL import Image, ImageDraw
    paths = [p for p in sorted(OUT.rglob("*.wav")) if not names or p.stem.startswith(tuple(names))]
    wide, tall, across, down = 300, 190, 5, 5
    for sheet in range(0, len(paths), across * down):
        image = Image.new("RGB", (across * wide, down * tall), (12, 14, 22))
        draw = ImageDraw.Draw(image)
        for i, path in enumerate(paths[sheet:sheet + across * down]):
            x, sr = read(path)
            x = x if x.ndim == 1 else x.mean(axis=1)
            left, top = i % across * wide, i // across * tall
            draw.text((left + 4, top + 2), "%s %.2fs" % (path.stem, len(x) / sr), fill=(230, 230, 240))
            columns = wide - 8
            for c in range(columns):
                part = x[int(c * len(x) / columns):max(int((c + 1) * len(x) / columns), int(c * len(x) / columns) + 1)]
                draw.line([(left + 4 + c, top + 36 - 20 * part.max()), (left + 4 + c, top + 36 - 20 * part.min())], fill=(120, 220, 210))
            size = 1024
            y = np.concatenate([np.zeros(size // 2), x, np.zeros(size // 2)])
            starts = np.linspace(0, len(y) - size, columns).astype(int)
            power = np.stack([np.abs(np.fft.rfft(y[s:s + size] * np.hanning(size))) for s in starts], axis=1)
            shown = np.exp(np.linspace(np.log(8000), np.log(50), 124))
            rows = np.clip((shown / (sr / size)).round().astype(int), 0, power.shape[0] - 1)
            db = np.clip(20 * np.log10(power[rows] / power.max() + 1e-6) / 66 + 1, 0, 1)
            db[shown > sr / 2] = 0
            colors = np.stack([db ** 1.5 * 255, db ** 2.5 * 230, np.sin(db * np.pi) * 140 + db ** 5 * 100], axis=2).clip(0, 255).astype(np.uint8)
            image.paste(Image.fromarray(colors), (left + 4, top + 60))
        image.save(Path(folder) / f"sounds_{sheet // (across * down) + 1:02d}.png")
    print(len(paths), "files drawn")


if __name__ == "__main__":
    options = [a for a in sys.argv[1:] if a.startswith("--")]
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    if "--check" in options:
        sys.exit(1 if check(names) else 0)
    for option in options:
        if option.startswith("--pictures="):
            pictures(option.split("=", 1)[1], names)
            sys.exit(0)
    wanted = [n for n in SOUNDS if not names or n.startswith(tuple(names))]
    with ProcessPoolExecutor(6) as pool:
        for name in pool.map(make, wanted, chunksize=4):
            pass
    print(len(wanted), "files written to", OUT)
    check(names)
