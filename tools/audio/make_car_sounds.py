#!/usr/bin/env python3
"""Sons de conduite (étape 32) : saut, graviers, boîte de vitesses, pétarade, tôle qui racle.
Tout est synthétisé ici, rien d'enregistré.

Lancer : python3 tools/audio/make_car_sounds.py   → assets/sounds/*.wav (mono, 16 bits, 44 100 Hz)
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import make_sounds as ms  # noqa: E402

RATE = 44100
ms.RATE = RATE
rng = np.random.default_rng(3232)
ms.rng = rng


def axis(sec):
	return np.arange(int(RATE * sec)) / RATE


def noise(sec):
	return rng.uniform(-1, 1, int(RATE * sec))


def onepole(x, cutoff):
	"""Passe-bas du premier ordre, deux fois (pente douce, sans sonner)."""
	a = 1.0 - np.exp(-2 * np.pi * cutoff / RATE)
	for _ in range(2):
		y = np.empty_like(x)
		s = 0.0
		for i, v in enumerate(x):
			s += a * (v - s)
			y[i] = s
		x = y
	return x


def high(x, cutoff):
	return x - onepole(x, cutoff)


def mix(sec, *layers):
	"""Additionne des couches (début en secondes, signal, niveau)."""
	out = np.zeros(int(RATE * sec))
	for at, x, gain in layers:
		i = int(at * RATE)
		n = min(len(x), len(out) - i)
		if n > 0:
			out[i:i + n] += x[:n] * gain
	return out


def drive(x, k):
	"""Saturation douce : du corps et du mordant."""
	return np.tanh(x * k) / np.tanh(k)


def ring(sec, freqs, decay, bright=1.0):
	"""Pièce de métal frappée : quelques résonances qui s'éteignent, les aiguës d'abord."""
	t = axis(sec)
	x = np.zeros_like(t)
	for k, f in enumerate(freqs):
		f = f * rng.uniform(0.985, 1.015)
		x += np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t / (decay / (1 + k * 0.45))) * bright ** k
	return x


def click(sec=0.05, freqs=(1900, 3300, 5200), decay=0.012, dull=0.4):
	"""Clic mécanique : attaque de bruit + métal bref."""
	t = axis(sec)
	return ring(sec, freqs, decay, 0.8) + dull * 2.0 * onepole(noise(sec), 3500) * np.exp(-t / 0.006)


def echo(x, sec, gains=((0.09, 0.16), (0.17, 0.1), (0.29, 0.06))):
	"""La rue répond : quelques retours assourdis."""
	out = np.zeros(int(RATE * sec))
	n = min(len(x), len(out))
	out[:n] += x[:n]
	soft = onepole(x, 1400)
	for at, g in gains:
		i = int(at * RATE)
		n = min(len(soft), len(out) - i)
		if n > 0:
			out[i:i + n] += soft[:n] * g * 2.0
	return out


def bang(length, crack, body, tone, decay, boom, mech=None, sat=2.2):
	"""crack : claquement ; body : coupure du souffle (Hz) ; tone : grave (Hz) ; decay : extinction (s)."""
	t = axis(length)
	snap = high(noise(0.012), 2500) * np.exp(-axis(0.012) / 0.0025)
	blast = onepole(noise(length), body) * np.exp(-t / decay)
	hiss = high(noise(length), 1800) * np.exp(-t / (decay * 0.45)) * 0.35
	low = np.sin(2 * np.pi * (tone * t - tone * 0.55 * t * t)) * np.exp(-t / (decay * 1.1))
	tail = onepole(noise(length), 420) * np.exp(-t / (decay * 3.2)) * 0.8
	x = mix(length, (0, blast / (np.abs(blast).max() + 1e-9), 1.0), (0, hiss, 1.0), (0, low, boom), (0, tail / (np.abs(tail).max() + 1e-9), 0.25))
	x = drive(x, sat)
	# Un peu moins de grave, du médium : on doit l'entendre aussi sur de petites enceintes.
	x = x - 0.55 * onepole(x, 170) + 0.5 * (onepole(x, 3200) - onepole(x, 700))
	x = x / np.abs(x).max()
	x = mix(length, (0, x, 0.85), (0, snap / (np.abs(snap).max() + 1e-9), crack))
	if mech is not None:
		x = mix(length, (0, x, 1.0), (0.045, mech, 0.12))
	return x


def thud(sec, f, slap, grit=0.0):
	"""Choc sur un corps : grave qui plonge, claque de peau ou de tissu."""
	t = axis(sec)
	low = np.sin(2 * np.pi * (f * t - f * 1.6 * t * t)) * np.exp(-t / 0.045)
	s = high(onepole(noise(sec), 3200), 500) * np.exp(-t / 0.012)
	x = low + s * slap
	if grit:
		x += onepole(noise(sec), 900) * np.exp(-t / 0.05) * grit * 4
	return drive(x, 1.8)


# ————————————————————————— Conduite —————————————————————————

def car_land():
	return mix(0.5, (0, thud(0.4, 68, 0.5, 0.5), 1.0), (0.05, ring(0.3, (210, 390, 640), 0.05), 0.35), (0.11, thud(0.2, 80, 0.3), 0.35))


def gravel(sec):
	"""Pneus sur la terre : grondement et mille petits cailloux."""
	x = onepole(noise(sec), 520) * 2.2
	n = len(x)
	for _ in range(int(sec * 260)):
		i = rng.integers(0, n - 700)
		k = int(rng.integers(120, 600))
		e = np.exp(-np.arange(k) / (k * 0.2))
		x[i:i + k] += high(rng.uniform(-1, 1, k), 900) * e * rng.uniform(0.05, 0.4)
	return ms.loopify(x, 0.2)


def shift():
	return mix(0.12, (0, click(0.05, (640, 1150, 1900), 0.012), 0.8), (0.03, thud(0.08, 110, 0.2), 0.6))


def backfire():
	return mix(0.3, *[(at, bang(0.12, 0.3, 1500, 130, 0.02, 0.7), g) for at, g in ((0, 1.0), (0.07, 0.6), (0.125, 0.4))])


def scrape(sec):
	"""Tôle qui racle un mur."""
	t = axis(sec)
	x = high(onepole(noise(sec), 4200), 700)
	for f in (930, 1710, 2630):
		x += 0.12 * np.sin(2 * np.pi * f * t + 3.0 * onepole(noise(sec), 60) * 40) * (0.6 + 0.4 * onepole(noise(sec), 25) * 12)
	return ms.loopify(x, 0.15)


def main():
	only = set(sys.argv[1:])
	table = {
		"car_land": (car_land, 0.9), "tire_gravel": (lambda: gravel(1.6), 0.7), "gear_shift": (shift, 0.5), "backfire": (backfire, 0.8), "car_scrape": (lambda: scrape(0.9), 0.6),
	}
	for name, (make, peak) in table.items():
		if not only or name in only:
			ms.save(name, make(), peak)


if __name__ == "__main__":
	main()
