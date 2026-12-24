"""Les stations de radio de Port-Mirabelle (étape 41, lot C) : cinq musiques composées et jouées par calcul, en boucle.
Tout est original : aucune mélodie, aucun son repris. Lancer : python3 tools/audio/make_radio.py [station…]
→ assets/sounds/radio_*.ogg (ffmpeg, Vorbis)"""
import os
import subprocess
import sys

import numpy as np

import make_sounds as ms

RATE = ms.RATE
hz = ms.hz
_cache = {}


def midi(m):
	return 440.0 * 2.0 ** ((m - 69) / 12.0)


def once(key, make):
	if key not in _cache:
		_cache[key] = make()
	return _cache[key]


def pick(m, sec, bright=0.5, decay=0.996):
	"""Corde pincée, gardée en mémoire (la même note revient souvent)."""
	return once(("pick", m, round(sec, 3), bright, decay), lambda: ms.pluck(midi(m), sec, bright, decay, seed=m * 7 + int(bright * 100)))


def adsr(n, a, d, s, r):
	t = np.arange(n) / RATE
	end = n / RATE
	e = np.minimum(1.0, t / max(a, 1e-4))
	e *= s + (1.0 - s) * np.exp(-np.maximum(0.0, t - a) / max(d, 1e-3))
	return e * np.clip((end - t) / max(r, 1e-3), 0.0, 1.0)


def saw(f, n, det=(0.996, 1.0, 1.005)):
	t = np.arange(n) / RATE
	x = np.zeros(n)
	for k, d in enumerate(det):
		x += 2.0 * ((f * d * t + 0.37 * k) % 1.0) - 1.0
	return x / len(det)


def organ(m, sec, bars=(1.0, 0.6, 0.35, 0.18, 0.0, 0.1), a=0.01, r=0.05):
	n = int(RATE * sec)
	t = np.arange(n) / RATE
	f = midi(m) * (1.0 + 0.004 * np.sin(2 * np.pi * 6.1 * t) / 1.0 * 0.4)
	ph = 2 * np.pi * np.cumsum(f) / RATE
	return sum(g * np.sin(ph * (k + 1)) for k, g in enumerate(bars)) * adsr(n, a, 0.4, 0.8, r)


def accordion(m, sec):
	"""Deux anches qui battent, un soufflet qui respire."""
	n = int(RATE * sec)
	t = np.arange(n) / RATE
	x = saw(midi(m), n, (0.9945, 1.0, 1.0055))
	x = ms.bandpass(x, 220, 3400)
	return x * adsr(n, 0.035, 0.3, 0.8, 0.06) * (0.9 + 0.1 * np.sin(2 * np.pi * 5.6 * t))


def whistle(m, sec):
	n = int(RATE * sec)
	t = np.arange(n) / RATE
	vib = 1.0 + 0.007 * np.sin(2 * np.pi * 5.4 * t) * np.clip((t - 0.12) / 0.2, 0, 1)
	slide = 1.0 - 0.05 * np.exp(-t * 34)
	ph = 2 * np.pi * np.cumsum(midi(m) * vib * slide) / RATE
	air = ms.bandpass(np.random.default_rng(m).normal(0, 1, n), midi(m) * 0.9, midi(m) * 1.3) * 0.1
	return (np.sin(ph) + 0.12 * np.sin(2 * ph) + air) * adsr(n, 0.03, 0.4, 0.75, 0.07)


def bass(m, sec, fat=0.5):
	n = int(RATE * sec)
	f = midi(m)
	t = np.arange(n) / RATE
	x = np.sin(2 * np.pi * f * t) + fat * ms.lowpass_fast(saw(f, n, (1.0,)), 520) + 0.2 * np.sin(4 * np.pi * f * t)
	return x * adsr(n, 0.006, 0.25, 0.55, 0.04)


def lead(m, sec, cut=2400):
	n = int(RATE * sec)
	x = ms.lowpass_fast(saw(midi(m), n), cut)
	return x * adsr(n, 0.01, 0.25, 0.6, 0.08)


def hat(sec=0.045, open_=False):
	return once(("hat", sec, open_), lambda: ms.highpass_fast(np.random.default_rng(3).normal(0, 1, int(RATE * sec)), 6500) * np.exp(-np.arange(int(RATE * sec)) / (RATE * (0.07 if open_ else 0.014))))


def clap():
	def make():
		n = int(RATE * 0.2)
		x = np.zeros(n)
		r = np.random.default_rng(8)
		for at in (0.0, 0.011, 0.023):
			i = int(at * RATE)
			m = n - i
			x[i:] += ms.bandpass(r.normal(0, 1, m), 900, 3500) * np.exp(-np.arange(m) / (RATE * (0.05 if at > 0.02 else 0.006)))
		return x
	return once("clap", make)


def rim():
	def make():
		n = int(RATE * 0.06)
		t = np.arange(n) / RATE
		return (np.sin(2 * np.pi * 1700 * t) + 0.6 * np.sin(2 * np.pi * 830 * t)) * np.exp(-t * 90)
	return once("rim", make)


def brush(sec=0.16):
	return once(("brush", sec), lambda: ms.bandpass(np.random.default_rng(5).normal(0, 1, int(RATE * sec)), 1800, 7000) * np.sin(np.pi * np.linspace(0, 1, int(RATE * sec))) ** 0.7)


def tom(m):
	def make():
		n = int(RATE * 0.3)
		t = np.arange(n) / RATE
		f = midi(m) * (1.0 + 0.6 * np.exp(-t * 28))
		return np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * 11)
	return once(("tom", m), make)


class Song:
	"""Une chanson en boucle : on y pose des sons au temps près ; tout ce qui dépasse la fin revient au début."""

	def __init__(self, bpm, bars, per_bar=4, swing=0.0):
		self.beat = 60.0 / bpm
		self.per = per_bar
		self.swing = swing
		self.x = np.zeros(int(RATE * self.beat * per_bar * bars))

	def add(self, sig, bar, beat, gain):
		half = beat * 2.0
		if self.swing and abs(half - round(half)) < 1e-6 and int(round(half)) % 2:
			beat += self.swing / 2.0
		i = int((bar * self.per + beat) * self.beat * RATE) % len(self.x)
		n = len(self.x)
		sig = sig * gain
		while len(sig):
			k = min(len(sig), n - i)
			self.x[i:i + k] += sig[:k]
			sig = sig[k:]
			i = 0

	def tune(self, bar, notes, voice, gain, stretch=1.0):
		"""notes : [(temps, durée, note midi)…]"""
		for at, dur, m in notes:
			self.add(voice(m, dur * self.beat * stretch), bar, at, gain)

	def echo(self, beats, gain, times=3):
		dry = self.x.copy()
		d = int(beats * self.beat * RATE)
		for k in range(1, times + 1):
			self.x += np.roll(ms.lowpass_fast(dry, 3200 / k), d * k) * gain ** k


# ————————————————————————— Les cinq stations —————————————————————————

def mirabelle():
	"""Radio Mirabelle : guitares manouches ensoleillées, contrebasse, balais, et quelqu'un qui siffle."""
	s = Song(176, 32, swing=0.3)
	# Sol majeur, grille de seize mesures.
	G, E7, Am, D7, Gd, C, Cm = [55, 59, 62, 64], [52, 56, 62, 64], [57, 60, 64, 67], [54, 60, 62, 69], [55, 59, 62, 67], [55, 60, 64, 67], [55, 60, 63, 67]
	grid = [G, G, E7, E7, Am, Am, D7, D7, G, Gd, C, Cm, G, D7, G, D7]
	roots = [43, 47, 40, 44, 45, 40, 50, 45, 43, 47, 48, 51, 43, 50, 43, 38]
	fifths = [50, 43, 47, 40, 40, 45, 45, 50, 50, 43, 43, 48, 50, 45, 50, 42]
	theme = [
		(0, [(0, 1, 74), (1, 0.5, 76), (1.5, 1, 79), (3, 1, 78)]), (1, [(0, 1.5, 76), (2, 1, 74), (3, 1, 71)]),
		(2, [(0, 1, 76), (1, 0.5, 74), (1.5, 1, 71), (3, 1, 68)]), (3, [(0, 2.5, 71)]),
		(4, [(0, 1, 72), (1, 0.5, 74), (1.5, 1, 76), (3, 1, 81)]), (5, [(0, 1.5, 79), (2, 1, 76), (3, 1, 72)]),
		(6, [(0, 1, 74), (1, 0.5, 72), (1.5, 1, 69), (3, 1, 66)]), (7, [(0, 1.5, 69), (2, 1, 72), (3, 0.9, 73)]),
		(8, [(0, 1, 74), (1, 0.5, 76), (1.5, 1, 79), (3, 1, 83)]), (9, [(0, 1.5, 81), (2, 1, 79), (3, 1, 76)]),
		(10, [(0, 0.5, 76), (0.5, 0.5, 79), (1, 1, 84), (2.5, 1.2, 79)]), (11, [(0, 0.5, 75), (0.5, 0.5, 79), (1, 1, 84), (2.5, 1.2, 80)]),
		(12, [(0, 1, 79), (1, 0.5, 78), (1.5, 0.5, 76), (2, 1.5, 74)]), (13, [(0, 0.5, 72), (0.5, 0.5, 74), (1, 0.5, 78), (1.5, 1.4, 76)]), (14, [(0, 3, 79)])]
	for b in range(32):
		c = grid[b % 16]
		s.add(pick(roots[b % 16], 0.5, 0.35, 0.992), b, 0, 0.62)
		s.add(pick(fifths[b % 16], 0.5, 0.35, 0.992), b, 2, 0.55)
		for k in range(4):
			for i, m in enumerate(c):
				# La « pompe » : sèche sur les temps forts, plus claquée sur les faibles.
				s.add(pick(m, 0.13 if k % 2 else 0.2, 0.75, 0.985), b, k + i * 0.012, 0.17 if k % 2 else 0.1)
			s.add(brush(0.15), b, k, 0.05 if k % 2 == 0 else 0.1)
		s.add(brush(0.07), b, 3.5, 0.05)
	for start in (0, 16):
		for bar, notes in theme:
			if start == 0:
				s.tune(start + bar, notes, whistle, 0.2)
			else:
				# À la reprise, la guitare solo double en croches roulées.
				for at, dur, m in notes:
					s.add(pick(m, 0.5, 0.85, 0.996), start + bar, at, 0.3)
					if dur >= 1:
						s.add(pick(m + (12 if m < 76 else -5), 0.3, 0.85, 0.994), start + bar, at + 0.5, 0.17)
						s.add(pick(m, 0.3, 0.85, 0.994), start + bar, at + 0.75, 0.13)
	return s.x


def biscuit():
	"""Fréquence Biscuit : funk électronique des tours, basse ronde, claquements, un riff têtu."""
	s = Song(104, 16)
	line = [[(0, 0.4, 33), (0.75, 0.2, 33), (1.5, 0.3, 36), (2.25, 0.2, 38), (2.75, 0.4, 40), (3.5, 0.3, 43)],
		[(0, 0.4, 33), (0.75, 0.2, 45), (1.5, 0.3, 43), (2.25, 0.2, 40), (2.75, 0.4, 38), (3.5, 0.3, 36)],
		[(0, 0.4, 38), (0.75, 0.2, 38), (1.5, 0.3, 41), (2.25, 0.2, 43), (2.75, 0.4, 45), (3.5, 0.3, 41)],
		[(0, 0.4, 40), (0.75, 0.2, 40), (1.5, 0.3, 43), (2.25, 0.2, 40), (2.75, 0.4, 38), (3.5, 0.3, 32)]]
	chords = [[57, 60, 64, 67], [57, 60, 64, 67], [57, 60, 62, 65], [56, 59, 62, 64]]
	riff = [(0.5, 0.2, 76), (1.0, 0.2, 76), (1.25, 0.2, 79), (1.75, 0.2, 76), (2.5, 0.2, 74), (3.0, 0.4, 72)]
	reply = [(0.5, 0.2, 76), (1.0, 0.2, 79), (1.25, 0.2, 81), (1.75, 0.3, 84), (2.5, 0.2, 81), (2.75, 0.2, 79), (3.25, 0.5, 76)]
	for b in range(16):
		full = not b in (7, 15)
		for at in ((0, 1.75, 2.5) if b % 2 else (0, 0.75, 2.5)):
			s.add(ms.kick(0.32), b, at, 0.85)
		for at in (1, 3):
			s.add(clap(), b, at, 0.36)
		for k in range(16):
			s.add(hat(0.05, k % 8 == 6), b, k / 4.0 + (0.03 if k % 2 else 0.0), 0.15 if k % 4 == 2 else 0.075)
		for at, dur, m in line[b % 4]:
			s.add(bass(m, dur * s.beat * 1.15, 0.9), b, at, 0.4)
		for at in (0.5, 1.75, 2.25, 3.25) if full else (0.5,):
			for m in chords[b % 4]:
				s.add(organ(m, 0.13, (1.0, 0.5, 0.6, 0.0, 0.3), 0.003, 0.03), b, at, 0.05)
		if b >= 4 and full:
			s.tune(b, riff if b % 2 == 0 else reply, lambda m, sec: lead(m, sec, 3200), 0.17)
		if not full:
			for i, m in enumerate((55, 52, 48, 45, 43, 40)):
				s.add(tom(m), b, 2.0 + i * 0.33, 0.45)
	s.echo(0.75, 0.22, 2)
	return s.x


def marine():
	"""Onde Marine : reggae lent du bord de l'eau, orgue à contretemps, mélodica, beaucoup d'écho."""
	s = Song(74, 16)
	chords = [[57, 60, 64], [57, 60, 64], [55, 59, 62], [55, 59, 62], [53, 57, 60], [53, 57, 60], [52, 56, 59], [52, 56, 62]]
	lines = [[(0, 0.7, 33), (1, 0.4, 36), (1.5, 0.4, 40), (2.5, 0.4, 40), (3, 0.6, 36)], [(0, 0.7, 33), (1, 0.4, 36), (1.5, 0.4, 40), (2.5, 0.9, 33)],
		[(0, 0.7, 31), (1, 0.4, 35), (1.5, 0.4, 38), (2.5, 0.4, 38), (3, 0.6, 35)], [(0, 0.7, 31), (1, 0.4, 35), (1.5, 0.4, 38), (2.5, 0.9, 31)],
		[(0, 0.7, 29), (1, 0.4, 33), (1.5, 0.4, 36), (2.5, 0.4, 36), (3, 0.6, 33)], [(0, 0.7, 29), (1, 0.4, 33), (1.5, 0.4, 36), (2.5, 0.9, 29)],
		[(0, 0.7, 28), (1, 0.4, 32), (1.5, 0.4, 35), (2.5, 0.4, 35), (3, 0.6, 32)], [(0, 0.7, 28), (1.5, 0.4, 28), (2, 0.4, 32), (2.5, 0.9, 35)]]
	tune = {0: [(0.5, 0.5, 76), (1, 0.5, 74), (1.5, 1.2, 72)], 1: [(0, 0.5, 69), (0.5, 0.5, 72), (1, 1.5, 76)], 2: [(0.5, 0.5, 74), (1, 0.5, 72), (1.5, 1.2, 71)], 3: [(0, 0.5, 67), (0.5, 0.5, 71), (1, 1.5, 74)],
		4: [(0.5, 0.5, 72), (1, 0.5, 71), (1.5, 1.2, 69)], 5: [(0, 0.5, 65), (0.5, 0.5, 69), (1, 1.5, 72)], 6: [(0, 1, 71), (1, 0.5, 68), (1.5, 1.8, 71)], 7: [(0, 0.5, 74), (0.5, 0.5, 72), (1, 2.2, 71)]}
	for b in range(16):
		c = chords[b % 8]
		s.add(ms.kick(0.4), b, 2, 0.8)
		s.add(rim(), b, 2, 0.24)
		s.add(rim(), b, 3.75 if b % 4 == 3 else 1.75, 0.1)
		for k in range(8):
			s.add(hat(0.05), b, k / 2.0 + (0.04 if k % 2 else 0), 0.085 if k % 2 else 0.05)
		for at, dur, m in lines[b % 8]:
			s.add(bass(m, dur * s.beat, 0.35), b, at, 0.52)
		for at in (0.5, 1.5, 2.5, 3.5):
			for m in c:
				s.add(organ(m + 12, 0.17, (1.0, 0.4, 0.5), 0.004, 0.05), b, at, 0.065)
				s.add(organ(m, 0.12, (1.0, 0.6, 0.3), 0.004, 0.04), b, at + 0.25, 0.03)
		if b >= 8 or b in (2, 3, 6, 7):
			s.tune(b, tune[b % 8], accordion, 0.13)
	s.echo(0.75, 0.42, 4)
	return s.x


def reglisse():
	"""Val-Réglisse FM : valse musette du village, accordéon, guitare et triangle."""
	s = Song(168, 48, per_bar=3)
	D, A7, G, Bm, Em, Fs = [57, 62, 66], [57, 61, 67], [59, 62, 67], [59, 62, 66], [59, 64, 67], [58, 61, 66]
	first = [D, D, A7, A7, A7, A7, D, D, D, D, G, G, Em, A7, D, A7]
	second = [Bm, Bm, Fs, Fs, Fs, Fs, Bm, Bm, G, G, D, D, Em, A7, D, D]
	root = {id(D): 38, id(A7): 45, id(G): 43, id(Bm): 47, id(Em): 40, id(Fs): 42}
	one = [[(0, 2, 78), (2, 1, 79)], [(0, 1, 81), (1, 1, 78), (2, 1, 74)], [(0, 2, 76), (2, 1, 78)], [(0, 3, 79)], [(0, 1, 79), (1, 1, 81), (2, 1, 79)], [(0, 1, 76), (1, 1, 73), (2, 1, 76)], [(0, 2, 78), (2, 1, 76)], [(0, 3, 74)],
		[(0, 2, 78), (2, 1, 79)], [(0, 1, 81), (1, 1, 83), (2, 1, 86)], [(0, 2, 83), (2, 1, 81)], [(0, 3, 79)], [(0, 1, 76), (1, 1, 79), (2, 1, 83)], [(0, 1, 81), (1, 1, 79), (2, 1, 76)], [(0, 3, 74)], []]
	two = [[(0, 1, 71), (1, 1, 74), (2, 1, 78)], [(0, 2, 83), (2, 1, 81)], [(0, 1, 82), (1, 1, 78), (2, 1, 73)], [(0, 3, 70)], [(0, 1, 70), (1, 1, 73), (2, 1, 76)], [(0, 2, 82), (2, 1, 79)], [(0, 1, 78), (1, 1, 74), (2, 1, 71)], [(0, 3, 71)],
		[(0, 1, 71), (1, 1, 74), (2, 1, 79)], [(0, 2, 83), (2, 1, 86)], [(0, 1, 81), (1, 1, 78), (2, 1, 74)], [(0, 3, 78)], [(0, 1, 79), (1, 1, 78), (2, 1, 76)], [(0, 1, 73), (1, 1, 76), (2, 1, 79)], [(0, 3, 74)], []]
	for part in range(3):
		grid, tune = (second, two) if part == 1 else (first, one)
		for b in range(16):
			bar = part * 16 + b
			c = grid[b]
			s.add(bass(root[id(c)] + (7 if b % 2 and c is not Fs else 0) - (12 if b % 2 and root[id(c)] > 44 else 0), 0.34, 0.3), bar, 0, 0.45)
			for k in (1, 2):
				for i, m in enumerate(c):
					s.add(pick(m, 0.2, 0.6, 0.988), bar, k + i * 0.01, 0.16)
					s.add(accordion(m, 0.12), bar, k, 0.035)
			for at, dur, m in tune[b]:
				s.add(accordion(m, dur * s.beat * 0.96), bar, at, 0.2)
				if part == 2:
					s.add(accordion(m - (3 if m % 12 in (6, 9, 2) else 4), dur * s.beat * 0.96), bar, at, 0.1)
				if dur >= 2 and b % 4 == 1:
					# Un petit tour d'ornement.
					s.add(accordion(m + 2, 0.07), bar, at + dur - 0.42, 0.13)
			s.add(hat(0.09, True), bar, 0 if b % 2 else 2, 0.05)
	return s.x


def nocturne():
	"""Nocturne 88 : synthétiseurs de fin de nuit, basse en croches, grande nappe, une mélodie qui s'éloigne."""
	s = Song(98, 16)
	chords = [[57, 60, 64, 71], [57, 60, 64, 72], [53, 57, 60, 67], [53, 57, 60, 69], [48, 55, 60, 64], [48, 55, 60, 67], [55, 59, 62, 69], [55, 59, 62, 66]]
	roots = [33, 33, 29, 29, 36, 36, 31, 31]
	tune = {4: [(0, 1.5, 76), (1.5, 0.5, 79), (2, 2, 74)], 5: [(0, 1.5, 72), (1.5, 0.5, 74), (2, 2, 76)], 6: [(0, 1.5, 74), (1.5, 0.5, 71), (2, 2, 67)], 7: [(0, 3.5, 69)],
		8: [(0, 1, 81), (1, 0.5, 79), (1.5, 1, 76), (3, 1, 74)], 9: [(0, 3, 76)], 10: [(0, 1, 77), (1, 0.5, 76), (1.5, 1, 72), (3, 1, 69)], 11: [(0, 3, 72)], 12: [(0, 1, 76), (1, 0.5, 79), (1.5, 1, 84), (3, 1, 83)], 13: [(0, 3, 79)], 14: [(0, 1, 78), (1, 0.5, 79), (1.5, 1, 81), (3, 1, 78)], 15: [(0, 3.5, 74)]}
	for b in range(16):
		c = chords[b % 8]
		n = int(RATE * s.beat * 4.0)
		for m in c:
			x = ms.lowpass_fast(saw(midi(m), n, (0.993, 1.0, 1.008)), 900 + 700 * (b % 8) / 8.0)
			s.add(x * adsr(n, 0.35, 1.0, 0.9, 0.4), b, 0, 0.085)
		for k in range(8):
			s.add(bass(roots[b % 8] + (12 if k in (3, 6) else 0), s.beat * 0.42, 1.0), b, k / 2.0, 0.34)
		for k in range(4):
			s.add(ms.kick(0.3), b, k, 0.62)
			s.add(hat(0.05), b, k + 0.5, 0.12)
		for k in (1, 3):
			s.add(ms.snare(0.24), b, k, 0.34)
			s.add(clap(), b, k, 0.12)
		for k in range(16):
			s.add(lead(c[(k * 3) % 4] + 12, s.beat * 0.2, 2600), b, k / 4.0, 0.045)
		if b in tune:
			s.tune(b, tune[b], lambda m, sec: lead(m, sec, 2000), 0.2)
	s.echo(0.75, 0.33, 3)
	return s.x


STATIONS = {"mirabelle": mirabelle, "biscuit": biscuit, "marine": marine, "reglisse": reglisse, "nocturne": nocturne}


def save(name, x):
	x = np.tanh(ms.normalize(x, 1.0) * 1.35)
	x = ms.normalize(x, 0.8)
	raw = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
	out = os.path.join(ms.OUT, "radio_" + name + ".ogg")
	subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "3", out], input=raw, check=True)
	print(name, round(len(x) / RATE, 1), "s", os.path.getsize(out) // 1024, "Ko")


if __name__ == "__main__":
	for name in sys.argv[1:] or STATIONS:
		save(name, STATIONS[name]())
