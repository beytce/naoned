#!/usr/bin/env python3
"""Sons de la rue (étape 41 et suivantes) : chat, appareil photo, papier, sifflet de course… Tout est calculé ici, rien
d'enregistré ni de repris.

Lancer : python3 tools/audio/make_street_sounds.py [noms…]   → assets/sounds/*.wav (mono, 16 bits, 44 100 Hz)
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import make_car_sounds as mc  # noqa: E402
import make_sounds as ms  # noqa: E402

RATE = 44100
rng = np.random.default_rng(4141)
mc.rng = rng
ms.rng = rng
axis, noise, onepole, high, mix, ring, click = mc.axis, mc.noise, mc.onepole, mc.high, mc.mix, mc.ring, mc.click


def meow():
	n = int(RATE * 0.62)
	t = np.arange(n) / RATE
	p = 520 + 260 * np.sin(np.pi * np.clip(t / 0.62, 0, 1)) - 130 * t
	open_ = np.sin(np.pi * np.clip(t / 0.62, 0, 1)) ** 0.7
	x = ms.voice(0.62, p, [(900, 300, 0.8), (1650, 420, 0.9), (2900, 600, 0.35)], 0.05)
	y = ms.voice(0.62, p, [(520, 160, 1.0)], 0.02)
	return (x * open_ + y * (1.0 - open_) * 0.7) * np.minimum(1.0, t / 0.05) * np.minimum(1.0, (0.62 - t) / 0.16)


def purr():
	t = axis(1.6)
	pulse = np.maximum(0.0, np.sin(2 * np.pi * 25 * t)) ** 3
	breath = 0.65 + 0.35 * np.sin(2 * np.pi * 0.8 * t)
	return onepole(noise(1.6), 420) * pulse * breath * np.minimum(1.0, t / 0.1) * np.minimum(1.0, (1.6 - t) / 0.2)


def shutter_photo():
	"""Miroir qui se lève, rideau, miroir qui retombe."""
	return mix(0.26, (0, click(0.05, (1500, 2700, 4300), 0.012, 0.6), 0.8), (0.03, high(noise(0.05), 2500) * np.exp(-axis(0.05) / 0.012), 0.35),
		(0.1, click(0.05, (1200, 2300, 3900), 0.014, 0.6), 1.0), (0.13, mc.thud(0.08, 240, 0.3), 0.35))


def paper_tear():
	t = axis(0.42)
	grain = (rng.random(len(t)) < 0.02 + 0.06 * t / 0.42) * rng.uniform(0.3, 1.0, len(t))
	x = high(noise(0.42), 1800) * (0.35 + 0.65 * onepole(grain, 900) / 0.1)
	return x * np.minimum(1.0, t / 0.02) * np.exp(-np.maximum(0, t - 0.3) / 0.04)


TABLE = {
	"meow": (meow, 0.55), "purr": (purr, 0.5), "shutter_photo": (shutter_photo, 0.6), "paper_tear": (paper_tear, 0.6),
}


def main():
	only = set(sys.argv[1:])
	for name, (make, peak) in TABLE.items():
		if not only or name in only:
			ms.save(name, make(), peak)


if __name__ == "__main__":
	main()
