"""Sons de l'étape 41, lot D, fabriqués par calcul (rien d'enregistré ni de repris) : cloche d'alarme, mèche, câble qui
grince, tôle qui s'arrache, sac jeté, ronflement, soupir de réveil, touche de clavier d'alarme.
Lancer : python3 tools/audio/make_coup_sounds.py [nom…]"""
import sys

import numpy as np

import make_sounds as ms

RATE = ms.RATE
rng = np.random.default_rng(414)


def ring(freqs, n, decay):
	t = np.arange(n) / RATE
	out = np.zeros(n)
	for i, f in enumerate(freqs):
		out += np.sin(2 * np.pi * f * t + i) * np.exp(-t * decay * (1 + i * 0.35)) / (1 + i * 0.6)
	return out


def alarm_bell():
	"""Une cloche de façade : un petit marteau très rapide sur une timbale d'acier, 2 s puis un souffle."""
	n = int(RATE * 2.1)
	out = np.zeros(n)
	hit = ring([1460.0, 2310.0, 3570.0, 4890.0], int(RATE * 0.35), 9.0)
	at = 0.0
	while at < 1.75:
		i = int(at * RATE)
		m = min(len(hit), n - i)
		out[i:i + m] += hit[:m] * rng.uniform(0.85, 1.0)
		at += 0.052
	return ms.bandpass(out, 500, 7000)


def fuse():
	"""La mèche qui siffle et crachote."""
	sec = 4.0
	n = int(RATE * sec)
	x = ms.bandpass(rng.normal(0, 1, n), 2400, 9000) * 0.5
	x *= 0.7 + 0.3 * np.abs(np.interp(np.arange(n), np.linspace(0, n, 90), rng.uniform(0, 1.4, 90)))
	for _ in range(90):
		i = int(rng.uniform(0, sec - 0.03) * RATE)
		m = int(RATE * rng.uniform(0.002, 0.012))
		x[i:i + m] += rng.normal(0, 1, m) * np.exp(-np.arange(m) / (m * 0.3)) * rng.uniform(0.5, 2.0)
	return x


def cable_creak():
	"""Un câble d'acier qu'on tend à rompre : grincement qui monte, petits craquements."""
	n = int(RATE * 0.9)
	t = np.arange(n) / RATE
	f = 96 + 70 * t + 9 * np.sin(2 * np.pi * 7.3 * t)
	ph = np.cumsum(f) / RATE
	saw = 2 * (ph % 1.0) - 1
	x = ms.bandpass(saw + rng.normal(0, 0.25, n), 380, 3400)
	x *= np.sin(np.pi * np.minimum(1, t / 0.9)) ** 0.6
	for at in (0.2, 0.46, 0.63, 0.74):
		i = int(at * RATE)
		m = int(RATE * 0.03)
		x[i:i + m] += rng.normal(0, 1, m) * np.exp(-np.arange(m) / (m * 0.18)) * 1.1
	return x


def metal_tear():
	"""Boulons qui cèdent un à un, tôle déchirée, masse qui bascule."""
	n = int(RATE * 1.3)
	out = np.zeros(n)
	for at, f in ((0.0, 210.0), (0.09, 260.0), (0.2, 180.0), (0.27, 330.0)):
		i = int(at * RATE)
		h = ring([f, f * 2.7, f * 5.1, f * 8.3], int(RATE * 0.5), 11.0) * 1.2
		m = min(len(h), n - i)
		out[i:i + m] += h[:m]
	m = int(RATE * 0.7)
	t = np.arange(m) / RATE
	tear = ms.bandpass(rng.normal(0, 1, m), 700, 5200) * (0.4 + 0.6 * (np.sin(2 * np.pi * (34 + 30 * t) * t) > 0)) * np.exp(-t * 3.2)
	i = int(0.12 * RATE)
	out[i:i + m] += tear * 1.1
	i = int(0.62 * RATE)
	k = n - i
	thud = ring([52.0, 81.0, 133.0, 404.0], k, 7.0) * 2.0 + ms.lowpass_fast(rng.normal(0, 1, k), 500) * np.exp(-np.arange(k) / (RATE * 0.05)) * 4
	out[i:] += thud
	return out


def bag_drop():
	"""Un sac de toile plein de billets : un poids mou, un froissement."""
	n = int(RATE * 0.36)
	t = np.arange(n) / RATE
	low = ms.lowpass_fast(rng.normal(0, 1, n), 260) * np.exp(-t * 26) * 7
	cloth = ms.bandpass(rng.normal(0, 1, n), 900, 4200) * np.exp(-np.abs(t - 0.05) * 22) * 0.35
	return low + cloth


def snore():
	"""Un dormeur : l'inspiration qui racle, un temps, l'expiration qui siffle à peine."""
	n = int(RATE * 3.4)
	t = np.arange(n) / RATE
	out = np.zeros(n)
	m = int(RATE * 1.15)
	u = np.arange(m) / RATE
	f = 31 + 7 * np.sin(np.pi * u / 1.15)
	ph = np.cumsum(f) / RATE
	pulse = np.exp(-((ph % 1.0) * 7.0))
	rasp = ms.bandpass(pulse * (1 + 0.8 * rng.normal(0, 1, m)), 110, 1300) * np.sin(np.pi * u / 1.15) ** 0.8
	out[:m] += rasp * 1.6
	i = int(1.6 * RATE)
	m = int(RATE * 1.2)
	u = np.arange(m) / RATE
	out[i:i + m] += ms.bandpass(rng.normal(0, 1, m), 500, 2100) * np.sin(np.pi * u / 1.2) ** 1.6 * 0.28
	return out


def wake_up():
	"""On se réveille en sursaut : une inspiration brusque, les draps."""
	n = int(RATE * 0.7)
	t = np.arange(n) / RATE
	gasp = ms.bandpass(rng.normal(0, 1, n), 700, 3600) * np.clip(t / 0.22, 0, 1) ** 2 * (t < 0.27) * 1.2
	cloth = ms.bandpass(rng.normal(0, 1, n), 500, 3000) * np.exp(-np.abs(t - 0.4) * 12) * 0.5
	return gasp + cloth


def key_beep():
	n = int(RATE * 0.09)
	t = np.arange(n) / RATE
	return (np.sin(2 * np.pi * 1320 * t) + 0.3 * np.sin(2 * np.pi * 2640 * t)) * np.minimum(1, t / 0.004) * np.minimum(1, (0.09 - t) / 0.02)


TABLE = {"alarm_bell": (alarm_bell, 0.5), "fuse": (fuse, 0.4), "cable_creak": (cable_creak, 0.5), "metal_tear": (metal_tear, 0.7), "bag_drop": (bag_drop, 0.55),
	"snore": (snore, 0.32), "wake_up": (wake_up, 0.4), "key_beep": (key_beep, 0.3)}


if __name__ == "__main__":
	only = set(sys.argv[1:])
	for name, (make, peak) in TABLE.items():
		if not only or name in only:
			ms.save(name, make(), peak)
