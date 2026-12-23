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


# — Gestes (étape 39) : portières, vitre, armes sorties et rechargées, menottes —

def cloth(sec, f=2600):
	"""Frottement de tissu : un souffle qui monte et retombe."""
	t = axis(sec)
	return high(onepole(noise(sec), f), 500) * np.sin(np.pi * t / sec) ** 2 * 2.0


def door_open():
	return mix(0.3, (0, click(0.05, (900, 1700, 2600), 0.01), 0.7), (0.035, thud(0.1, 170, 0.35), 0.5), (0.05, cloth(0.22, 900), 0.35))


def door_close():
	return mix(0.45, (0, cloth(0.09, 1200), 0.3), (0.06, thud(0.26, 88, 0.5), 1.0), (0.07, thud(0.12, 190, 0.3), 0.5), (0.095, click(0.05, (1200, 2100, 3000), 0.01), 0.35))


def glass_break():
	x = mix(0.8, (0, thud(0.1, 240, 0.6), 0.6), (0, high(noise(0.09), 2400) * np.exp(-axis(0.09) * 55), 0.7))
	for _ in range(34):
		f = rng.uniform(2300, 7200)
		x = x + mix(0.8, (0.01 + rng.exponential(0.12), ring(0.14, (f, f * 1.47), rng.uniform(0.012, 0.04)), rng.uniform(0.05, 0.22)))
	return x


def draw_gun():
	return mix(0.26, (0, cloth(0.14), 0.5), (0.11, click(0.05, (1500, 2700, 4100), 0.009), 0.6), (0.15, click(0.05, (1100, 2000, 3300), 0.012), 0.4))


def reload_out():
	return mix(0.3, (0.0, click(0.05, (1000, 1900, 3100), 0.012), 0.7), (0.06, cloth(0.16, 1800), 0.4))


def reload_in():
	return mix(0.35, (0, thud(0.08, 260, 0.4), 0.6), (0.0, click(0.05, (1300, 2300, 3600), 0.012), 0.6), (0.13, click(0.06, (800, 1600, 2900), 0.018), 0.9))


def cuffs():
	return mix(0.5, *[(at, click(0.05, (2100, 3400, 5100), 0.01), g) for at, g in ((0, 0.6), (0.035, 0.6), (0.07, 0.7), (0.1, 1.0), (0.26, 0.6), (0.29, 0.6), (0.33, 1.0))])


# — Le héros vivant (étape 40) : coups dans l'air, chute, souffle —

def swing(sec, lo, hi):
	"""Un membre ou une batte qui fend l'air : un souffle qui monte puis retombe."""
	t = axis(sec) / sec
	n = noise(sec)
	env = np.exp(-((t - 0.45) / 0.2) ** 2)
	return (high(onepole(n, hi), lo) * env + high(onepole(n, hi * 0.5), lo * 0.5) * env ** 2 * 0.8) * 3


def body_fall():
	return mix(0.4, (0, thud(0.28, 74, 0.35, 0.35), 1.0), (0.06, thud(0.18, 105, 0.3), 0.4), (0.03, cloth(0.24, 1500), 0.5))


def breath(sec, low, peak_at):
	"""Souffle bref, bouche ouverte : du bruit passé dans deux résonances douces, sans voix."""
	t = axis(sec) / sec
	n = noise(sec)
	env = np.where(t < peak_at, t / peak_at, np.exp(-(t - peak_at) * 5.5)) * (1 - t) ** 0.5
	return (high(onepole(n, low), 260) + 0.45 * high(onepole(n, low * 2.4), low * 1.5)) * env * 3


# — Le parcours témoin (étape 40) : talons, tiroir-caisse, radio, coffre-fort, barrière, coffre de voiture —

def skid_shoe():
	"""Une semelle qui freine sur la pierre : un frottement bref, sans crissement."""
	sec = 0.2
	t = axis(sec) / sec
	n = noise(sec)
	return mix(0.24, (0, high(onepole(n, 3000), 700) * np.exp(-t * 3.4) * (1 - np.exp(-t * 40)) * 3, 1.0), (0.05, thud(0.12, 120, 0.3), 0.35))


def till():
	"""Le tiroir jaillit : ressort, bois, une petite clochette étouffée."""
	t = axis(0.5)
	ding = (np.sin(2 * np.pi * 2093 * t) + 0.4 * np.sin(2 * np.pi * 4200 * t)) * np.exp(-t * 11)
	return mix(0.62, (0, click(0.06, (900, 1700), 0.012), 0.8), (0.03, thud(0.14, 150, 0.4), 0.8), (0.05, ding, 0.28), (0.1, click(0.05, (1300, 2600), 0.01), 0.4))


def radio():
	"""Un poste de police : deux déclics, un souffle, une voix de ferraille sans un mot."""
	sec = 0.7
	t = axis(sec)
	n = high(onepole(noise(sec), 2600), 900)
	talk = np.sin(2 * np.pi * (240 + 60 * np.sin(2 * np.pi * 3.1 * t)) * t) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 7.3 * t + 0.6)))
	voice = drive(high(onepole(talk + 0.3 * noise(sec), 2200), 700), 3)
	env = np.minimum(1, np.minimum(t * 30, (sec - t) * 30))
	return mix(0.86, (0, click(0.04, (1800, 3100), 0.008), 0.8), (0.05, (n * 0.9 + voice * 0.7) * env, 0.6), (0.77, click(0.04, (1500, 2700), 0.008), 0.8))


def vault_open():
	"""Une tonne d'acier : les verrous reculent, la porte s'ébranle et roule sur ses gonds."""
	sec = 1.3
	t = axis(sec)
	rumble = onepole(noise(sec), 130) * 9 * np.sin(np.pi * np.minimum(1, t / sec)) ** 0.7
	groan = np.sin(2 * np.pi * (88 + 10 * np.sin(2 * np.pi * 0.9 * t)) * t) * np.sin(np.pi * t / sec) ** 2 * (0.7 + 0.3 * np.sin(2 * np.pi * 23 * t))
	return mix(1.75, (0, click(0.09, (420, 980, 1900), 0.03), 0.9), (0.08, rumble, 0.6), (0.14, groan, 0.3), (1.3, thud(0.34, 58, 0.4), 1.0))


def boom_gate():
	"""La barrière : un moteur électrique qui grimpe, un butoir."""
	sec = 1.0
	t = axis(sec)
	hum = np.sign(np.sin(2 * np.pi * (70 + 26 * np.minimum(1, t * 4)) * t)) * 0.5
	env = np.minimum(1, np.minimum(t * 14, (sec - t) * 10))
	return mix(1.3, (0, click(0.05, (700, 1500), 0.012), 0.8), (0.05, onepole(hum, 520) * env, 0.7), (1.04, thud(0.2, 95, 0.35), 0.7))


def boot_close():
	"""Le coffre qui claque, plus creux qu'une portière."""
	return mix(0.4, (0, thud(0.26, 92, 0.4, 0.4), 1.0), (0.012, click(0.05, (640, 1350), 0.012), 0.6), (0.05, thud(0.2, 140, 0.3), 0.35))


def main():
	only = set(sys.argv[1:])
	table = {
		"car_land": (car_land, 0.9), "tire_gravel": (lambda: gravel(1.6), 0.7), "gear_shift": (shift, 0.5), "backfire": (backfire, 0.8), "car_scrape": (lambda: scrape(0.9), 0.6),
		"car_door_open": (door_open, 0.6), "car_door_close": (door_close, 0.85), "glass_break": (glass_break, 0.7), "draw_gun": (draw_gun, 0.5),
		"draw_cloth": (lambda: cloth(0.2), 0.45), "reload_out": (reload_out, 0.5), "reload_in": (reload_in, 0.6), "cuffs": (cuffs, 0.6),
		"swing_light": (lambda: swing(0.17, 500, 2600), 0.5), "swing_heavy": (lambda: swing(0.27, 260, 1500), 0.6), "body_fall": (body_fall, 0.8),
		"hurt_breath": (lambda: breath(0.24, 1000, 0.1), 0.5), "breath_tired": (lambda: breath(0.75, 800, 0.35), 0.35),
		"skid_shoe": (skid_shoe, 0.55), "till": (till, 0.6), "radio": (radio, 0.45), "vault_open": (vault_open, 0.9), "boom_gate": (boom_gate, 0.6), "boot_close": (boot_close, 0.8),
	}
	for name, (make, peak) in table.items():
		if not only or name in only:
			ms.save(name, make(), peak)


if __name__ == "__main__":
	main()
