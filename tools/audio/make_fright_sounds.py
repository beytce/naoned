"""Cris et sursauts, fabriqués par calcul (rien d'enregistré ni de repris) : une voix de figurine, tirée d'un souffle et
d'un « larynx » (impulsions), passée dans trois résonances qui font la voyelle.
Lancer : python3 tools/audio/make_fright_sounds.py [nom…]"""
import sys

import numpy as np

import make_sounds as ms

RATE = ms.RATE
rng = np.random.default_rng(77)


def resonance(x, f, width):
	"""Un formant : résonateur à deux pôles."""
	r = np.exp(-np.pi * width / RATE)
	a1 = -2 * r * np.cos(2 * np.pi * f / RATE)
	a2 = r * r
	out = np.zeros(len(x))
	y1 = y2 = 0.0
	g = 1 - r
	for i in range(len(x)):
		y = g * x[i] - a1 * y1 - a2 * y2
		out[i] = y
		y2, y1 = y1, y
	return out


def voice(sec, pitch, formants, hoarse=0.12, attack=0.03, release=0.18):
	"""pitch : fonction du temps (0 … 1) → Hz."""
	n = int(RATE * sec)
	u = np.arange(n) / n
	f = np.array([pitch(x) for x in u]) * (1 + 0.012 * np.sin(2 * np.pi * 23 * u * sec) + 0.006 * np.cumsum(rng.normal(0, 1, n)) / np.sqrt(n))
	phase = np.cumsum(f) / RATE
	saw = 2 * (phase % 1.0) - 1
	source = np.diff(saw, prepend=0) * 0.5 + saw * 0.35 + rng.normal(0, 1, n) * hoarse
	out = np.zeros(n)
	for i, (fr, w, a) in enumerate(formants):
		out += resonance(source, fr, w) * a
	t = u * sec
	env = np.minimum(1, t / attack) * np.minimum(1, (sec - t) / release) ** 1.3
	return out / (np.max(np.abs(out)) + 1e-9) * env


def cry_high():
	"""« Aaah ! » aigu et bref, qui monte puis retombe."""
	return voice(0.75, lambda x: 560 + 260 * np.sin(np.pi * min(1, x * 1.25)) - 120 * x, [(950, 120, 1.0), (1500, 150, 0.7), (2900, 220, 0.35)])


def cry_low():
	"""« Ouah ! » plus grave."""
	return voice(0.62, lambda x: 230 + 130 * np.sin(np.pi * min(1, x * 1.3)) - 40 * x, [(720, 110, 1.0), (1180, 130, 0.7), (2500, 200, 0.3)], hoarse=0.18)


def gasp():
	"""Une inspiration brusque, avec un petit « hh ! »."""
	n = int(RATE * 0.42)
	t = np.arange(n) / RATE
	air = ms.bandpass(rng.normal(0, 1, n), 900, 4200) * np.clip(t / 0.16, 0, 1) ** 2 * (t < 0.2)
	hi = voice(0.42, lambda x: 520 + 180 * x, [(600, 110, 0.8), (1900, 160, 0.6)], hoarse=0.5, attack=0.12, release=0.2) * 0.35
	return air + hi


def crowd_cry():
	"""La salle entière : une douzaine de voix, chacune à son moment."""
	n = int(RATE * 1.9)
	out = np.zeros(n)
	for k in range(12):
		high = k % 2 == 0
		base = rng.uniform(430, 640) if high else rng.uniform(190, 290)
		up = rng.uniform(0.25, 0.5)
		sec = rng.uniform(0.5, 1.0)
		form = [(rng.uniform(820, 1000), 130, 1.0), (rng.uniform(1300, 1650), 150, 0.6), (2800, 230, 0.3)] if high else [(rng.uniform(640, 760), 110, 1.0), (1150, 140, 0.6), (2450, 200, 0.25)]
		v = voice(sec, lambda x: base * (1 + up * np.sin(np.pi * x)), form, hoarse=0.2) * rng.uniform(0.35, 1.0)
		i = int(RATE * rng.uniform(0.0, 0.75))
		m = min(len(v), n - i)
		out[i:i + m] += v[:m]
	return ms.bandpass(out, 180, 5200)


TABLE = {"cry_high": (cry_high, 0.42), "cry_low": (cry_low, 0.45), "gasp": (gasp, 0.35), "crowd_cry": (crowd_cry, 0.6)}


if __name__ == "__main__":
	only = set(sys.argv[1:])
	for name, (make, peak) in TABLE.items():
		if not only or name in only:
			ms.save(name, make(), peak)
