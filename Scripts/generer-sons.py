#!/usr/bin/env python3
"""Synthétise les sons originaux de l'app (bois, tambour, kayamb). Usage : generer-sons.py <dossier>"""
import pathlib, sys, wave
import numpy as np

F = 32000
rng = np.random.default_rng(974)


def t(d): return np.arange(int(F * d)) / F


def bois(freq, d=0.12, force=1.0):
    x = t(d)
    s = sum(a * np.sin(2 * np.pi * freq * k * x) * np.exp(-x * q) for k, a, q in ((1, 1, 45), (2.76, .5, 70), (5.4, .25, 110)))
    clic = rng.normal(size=x.size) * np.exp(-x * 900) * .5
    return force * (s + clic)


def grains(d, densite=0.5, haut=0.9):
    x = t(d)
    n = rng.normal(size=x.size)
    n = np.diff(n, prepend=0) * haut
    return n * np.sin(np.pi * np.minimum(x / d, 1)) ** 2 * densite


def note(freq, d, q=6):
    x = t(d)
    return (np.sin(2 * np.pi * freq * x) + .35 * np.sin(4 * np.pi * freq * x) + .12 * np.sin(6 * np.pi * freq * x)) * np.exp(-x * q) * np.minimum(x * 200, 1)


def mixer(*p):
    n = max(int(F * d) + s.size for d, s in p)
    r = np.zeros(n)
    for d, s in p: i = int(F * d); r[i:i + s.size] += s
    return r


SONS = {
    "coup": mixer((0, bois(420))),
    "prise": mixer((0, bois(300, .14, 1.1)), (.035, bois(520, .1, .8))),
    "roque": mixer((0, bois(420, .1, .9)), (.09, bois(360, .12))),
    "echec": mixer((0, bois(420, .1)), (.03, note(880, .25, 14) * .5)),
    "promotion": mixer((0, bois(420, .1, .7)), (.05, note(523, .3)), (.13, note(659, .3)), (.21, note(784, .45))),
    "debut": mixer((0, grains(.18, .35)), (.12, bois(300, .15)), (.24, bois(420, .15))),
    "victoire": mixer((0, note(392, .4)), (.12, note(523, .4)), (.24, note(659, .4)), (.36, note(784, .9, 4)), (.36, grains(.4, .25))),
    "defaite": mixer((0, note(392, .5)), (.18, note(349, .5)), (.36, note(294, .9, 4))),
    "nulle": mixer((0, note(440, .5)), (.2, note(440, .8, 5))),
    "juste": mixer((0, note(659, .25, 10)), (.08, note(988, .4, 8))),
    "faux": mixer((0, bois(180, .2, 1)), (.09, bois(150, .22, .9))),
    "temps": mixer((0, bois(900, .05, .7))),
    "badge": mixer((0, grains(.3, .3)), (.05, note(587, .35)), (.15, note(740, .35)), (.25, note(880, .8, 5))),
}
d = pathlib.Path(sys.argv[1]); d.mkdir(parents=True, exist_ok=True)
for nom, s in SONS.items():
    s = s / np.abs(s).max() * .7
    s[-200:] *= np.linspace(1, 0, 200)
    with wave.open(str(d / f"{nom}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(F); w.writeframes((s * 32767).astype("<i2").tobytes())
