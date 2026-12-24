"""Sons de l'étape 41, lot C, fabriqués par calcul (rien d'enregistré ni de repris) :
sirènes des pompiers et de l'ambulance, feu qui crépite, jet d'eau, dévidoir, treuil. Les sons en boucle finissent
comme ils commencent. Lancer : python3 tools/audio/make_rescue_sounds.py [nom…]"""
import sys

import numpy as np

import make_sounds as ms

RATE = ms.RATE
rng = np.random.default_rng(41)


def reed(freqs, n, bright=0.5):
	"""Cornes de camion : dents de scie adoucies, plusieurs trompes un peu désaccordées."""
	t = np.arange(n) / RATE
	out = np.zeros(n)
	for f in freqs:
		for det in (0.997, 1.0, 1.004):
			for h in range(1, 9):
				out += np.sin(2 * np.pi * f * det * h * t + h) * bright ** (h - 1) / h
	return out


def siren_fire():
	"""« Pin-pon » : deux notes tenues, une quarte d'écart, 1,1 s chacune."""
	n = int(RATE * 0.62)
	edge = np.minimum(1.0, np.minimum(np.arange(n), n - np.arange(n)) / (RATE * 0.02))
	a = reed([435.0], n, 0.62) * edge
	b = reed([488.0], n, 0.62) * edge
	x = np.concatenate([a, b, a, b])
	return ms.bandpass(x, 250, 3600)


def siren_medic():
	"""Trois tons rapides qui montent, puis redescendent : plus aigu, plus pressé."""
	out = []
	for f in (420.0, 516.0, 420.0):
		n = int(RATE * 0.27)
		edge = np.minimum(1.0, np.minimum(np.arange(n), n - np.arange(n)) / (RATE * 0.015))
		out.append(reed([f], n, 0.5) * edge)
	out.append(np.zeros(int(RATE * 0.42)))
	x = np.concatenate(out)
	return ms.bandpass(np.concatenate([x, x]), 280, 4200)


def fire_crackle():
	sec = 4.0
	n = int(RATE * sec)
	base = ms.lowpass_fast(rng.normal(0, 1, n), 220) * 3.0
	t = np.arange(n) / RATE
	base *= 0.7 + 0.3 * np.sin(2 * np.pi * 1.25 * t) * np.sin(2 * np.pi * 0.5 * t + 1)
	out = base * 0.5
	for _ in range(150):
		at = int(rng.uniform(0, sec - 0.06) * RATE)
		m = int(RATE * rng.uniform(0.004, 0.03))
		c = ms.highpass_fast(rng.normal(0, 1, m), rng.uniform(900, 3000)) * np.exp(-np.arange(m) / (m * 0.22))
		out[at:at + m] += c * rng.uniform(0.2, 1.3) ** 2
	return ms.loopify(out, 0.4)


def water_jet():
	sec = 3.0
	n = int(RATE * sec)
	x = ms.bandpass(rng.normal(0, 1, n), 700, 6500) * 0.8 + ms.bandpass(rng.normal(0, 1, n), 120, 600) * 0.9
	t = np.arange(n) / RATE
	return ms.loopify(x * (0.86 + 0.14 * np.sin(2 * np.pi * 7.0 * t)), 0.4)


def reel_out():
	"""Le dévidoir : un cliquet régulier qui ralentit, la toile qui frotte."""
	sec = 1.9
	n = int(RATE * sec)
	out = ms.bandpass(rng.normal(0, 1, n), 300, 1500) * 0.12 * np.sin(np.pi * np.linspace(0, 1, n)) ** 0.5
	at = 0.03
	step = 0.055
	while at < sec - 0.06:
		m = int(RATE * 0.03)
		t = np.arange(m) / RATE
		tick = (np.sin(2 * np.pi * 1450 * t) + 0.6 * np.sin(2 * np.pi * 2300 * t)) * np.exp(-t * 170) + rng.normal(0, 0.4, m) * np.exp(-t * 300)
		i = int(at * RATE)
		out[i:i + m] += tick * rng.uniform(0.5, 0.8)
		at += step
		step *= 1.03
	return out


def winch():
	"""Un cran du treuil : le moteur électrique qui peine et le cliquet."""
	sec = 0.5
	n = int(RATE * sec)
	t = np.arange(n) / RATE
	hum = np.sign(np.sin(2 * np.pi * 92 * t)) * 0.3 + np.sin(2 * np.pi * 184 * t) * 0.5 + np.sin(2 * np.pi * 735 * t) * 0.14
	hum = ms.lowpass_fast(hum, 1400) * np.sin(np.pi * np.linspace(0, 1, n)) ** 0.4
	k = int(RATE * 0.02)
	hum[:k] += rng.normal(0, 0.9, k) * np.exp(-np.arange(k) / (k * 0.25))
	return hum


def radio_babble():
	"""L'animateur : une voix sans mots (syllabes calculées), au ton de quelqu'un qui raconte, dans un petit haut-parleur."""
	sec = 5.2
	n = int(RATE * sec)
	out = np.zeros(n)
	vowels = [(700, 1150), (420, 1950), (310, 2250), (480, 900), (340, 780), (560, 1700)]
	at = 0.12
	k = 0
	while at < sec - 0.35:
		d = rng.uniform(0.085, 0.17)
		phrase = (at % 1.75) / 1.75
		f0 = 142 * (1.18 - 0.32 * phrase) * rng.uniform(0.95, 1.07)
		a, b = vowels[int(rng.integers(0, len(vowels)))]
		v = ms.voice(d, f0, [(a, 90, 1.0), (b, 140, 0.6), (2600, 260, 0.25)], 0.1)
		m = len(v)
		v = v * np.sin(np.pi * np.linspace(0, 1, m)) ** 0.6
		if rng.random() < 0.4:
			c = int(RATE * 0.03)
			v[:c] += ms.highpass_fast(rng.normal(0, 1, c), 2600) * 0.35 * np.max(np.abs(v))
		i = int(at * RATE)
		j = min(n, i + m)
		out[i:j] += v[: j - i] * rng.uniform(0.7, 1.0)
		at += d * rng.uniform(0.9, 1.15)
		k += 1
		if phrase > 0.84:
			at += rng.uniform(0.16, 0.3)
	return ms.bandpass(out, 260, 3400)


def radio_tune():
	"""On tourne le bouton : souffle, sifflement qui glisse, clic."""
	n = int(RATE * 0.34)
	t = np.arange(n) / RATE
	f = 900 + 1700 * np.abs(np.sin(2 * np.pi * 3.1 * t))
	x = ms.bandpass(rng.normal(0, 1, n), 500, 5200) * 0.7 + 0.25 * np.sin(2 * np.pi * np.cumsum(f) / RATE)
	x *= np.minimum(1, t / 0.01) * np.minimum(1, (0.34 - t) / 0.05)
	c = int(RATE * 0.012)
	x[:c] += np.exp(-np.arange(c) / (c * 0.2)) * 1.6
	return x


TABLE = {"radio_babble": (radio_babble, 0.5), "radio_tune": (radio_tune, 0.45), "siren_fire": (siren_fire, 0.55), "siren_medic": (siren_medic, 0.5), "fire_crackle": (fire_crackle, 0.6), "water_jet": (water_jet, 0.5), "reel_out": (reel_out, 0.5), "winch": (winch, 0.45)}


if __name__ == "__main__":
	only = set(sys.argv[1:])
	for name, (make, peak) in TABLE.items():
		if not only or name in only:
			ms.save(name, make(), peak)
