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


def horn_note(sec, freqs, soft=0.012):
	"""Corne à air : des harmoniques franches, une attaque nette."""
	t = axis(sec)
	x = sum(np.tanh(2.2 * np.sin(2 * np.pi * f * t + 0.3 * np.sin(2 * np.pi * 5.5 * t))) for f in freqs) / len(freqs)
	return onepole(x, 3600) * np.minimum(1.0, t / soft) * np.minimum(1.0, (sec - t) / 0.05)


def race_beep():
	return horn_note(0.2, (415, 622))


def race_go():
	return horn_note(0.62, (622, 830, 1245))


def race_gate():
	"""Porte franchie : deux notes de carillon qui montent."""
	return mix(0.5, (0, ring(0.4, (1175, 2350, 3530), 0.12), 0.6), (0.07, ring(0.4, (1568, 3136, 4700), 0.14), 0.8))


def race_lap():
	return mix(0.9, *[(i * 0.09, ring(0.7, (f, f * 2, f * 3.01), 0.2), 0.7) for i, f in enumerate((784, 988, 1175))])


def race_win():
	"""Petite fanfare de cornes : trois brèves, une tenue, et la foule dessous."""
	parts = [(0.0, horn_note(0.13, (392, 494)), 0.7), (0.16, horn_note(0.13, (392, 494)), 0.7), (0.32, horn_note(0.13, (440, 554)), 0.75), (0.5, horn_note(0.85, (494, 622, 784)), 1.0)]
	return mix(1.9, *parts, (0.3, crowd_cheer()[: int(RATE * 1.55)], 0.55))


def crowd_cheer():
	"""Une petite foule qui crie : des voix qui montent, chacune à sa hauteur, et des mains qui claquent."""
	n = int(RATE * 2.0)
	out = np.zeros(n)
	for i in range(16):
		sec = rng.uniform(0.7, 1.4)
		m = int(RATE * sec)
		t = np.arange(m) / RATE
		p = rng.uniform(170, 420) * (1.0 + 0.28 * np.sin(np.pi * np.clip(t / sec, 0, 1)) + 0.015 * np.sin(2 * np.pi * rng.uniform(5, 7) * t))
		v = ms.voice(sec, p, [(rng.uniform(650, 850), 200, 0.9), (rng.uniform(1100, 1500), 300, 0.7), (2700, 500, 0.3)], 0.12)
		v = v[:m] * np.sin(np.pi * np.clip(t / sec, 0, 1)) ** 0.6
		at = int(rng.uniform(0, 0.55) * RATE)
		k = min(len(v), n - at)
		out[at:at + k] += v[:k] * rng.uniform(0.4, 1.0)
	for i in range(60):
		c = click(0.03, (1400, 2300, 3300), 0.006, 0.9)
		at = int(rng.uniform(0.05, 1.8) * RATE)
		k = min(len(c), n - at)
		out[at:at + k] += c[:k] * rng.uniform(0.2, 0.7)
	t = np.arange(n) / RATE
	return out * np.minimum(1.0, t / 0.1) * np.minimum(1.0, (2.0 - t) / 0.5)


def boot_open():
	"""Le verrou lâche, le hayon monte sur ses vérins."""
	t = axis(0.3)
	lift = onepole(noise(0.3), 900) * np.sin(np.pi * np.minimum(1.0, t / 0.3)) ** 1.4
	return mix(0.5, (0, click(0.05, (820, 1700, 2600), 0.012, 0.5), 0.9), (0.02, mc.thud(0.14, 150, 0.3), 0.5), (0.06, lift, 0.5), (0.36, mc.thud(0.1, 210, 0.25), 0.3))


def keys():
	"""Un trousseau qu'on fait sauter dans la main."""
	parts = []
	for at in (0.0, 0.05, 0.085, 0.16, 0.2, 0.27, 0.31):
		f = rng.uniform(2600, 5200)
		parts.append((at, ring(0.22, (f, f * 1.51, f * 2.12), 0.035 + rng.uniform(0, 0.03)), rng.uniform(0.35, 0.9)))
	return mix(0.56, *parts)


def tap_water():
	"""Un verre qu'on remplit au robinet : le jet, et la note qui monte avec l'eau."""
	sec = 1.7
	t = axis(sec)
	jet = high(onepole(noise(sec), 5200), 700) * 0.7
	f = 420 + 620 * (t / sec) ** 1.4
	fill = onepole(noise(sec), 1500) * (0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(f) / RATE))
	return (jet * 0.5 + fill) * np.minimum(1.0, t / 0.08) * np.minimum(1.0, (sec - t) / 0.12)


def snatch():
	"""Un objet arraché des mains : un coup de vent, une manche qui claque."""
	t = axis(0.3)
	wind = high(onepole(noise(0.3), 3800), 500) * np.exp(-((t - 0.11) / 0.06) ** 2)
	return mix(0.34, (0, wind, 1.0), (0.13, mc.thud(0.08, 260, 0.2), 0.45))


TABLE = {
	"boot_open": (boot_open, 0.7), "keys": (keys, 0.5), "tap_water": (tap_water, 0.45), "snatch": (snatch, 0.55),
	"race_beep": (race_beep, 0.55), "race_go": (race_go, 0.6), "race_gate": (race_gate, 0.45), "race_lap": (race_lap, 0.5), "race_win": (race_win, 0.65), "crowd_cheer": (crowd_cheer, 0.55),
	"meow": (meow, 0.55), "purr": (purr, 0.5), "shutter_photo": (shutter_photo, 0.6), "paper_tear": (paper_tear, 0.6),
}


def main():
	only = set(sys.argv[1:])
	for name, (make, peak) in TABLE.items():
		if not only or name in only:
			ms.save(name, make(), peak)


if __name__ == "__main__":
	main()
