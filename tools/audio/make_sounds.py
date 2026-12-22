#!/usr/bin/env python3
"""Fabrique les sons de la ville (étape 18) : tout est synthétisé ici, aucun enregistrement.

Lancer : python3 tools/audio/make_sounds.py   → assets/sounds/*.wav (mono, 16 bits, 22 050 Hz)

Boucles (ambiances, moteurs, pluie, vent) : la fin se fond dans le début, elles tournent sans à-coup.
Pas : trois variantes par sol (pierre, bitume, herbe, sable, bois, carrelage, flaque).
"""
import os
import sys
import wave

import numpy as np

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "sounds")
rng = np.random.default_rng(1859)


def t_axis(sec):
	return np.arange(int(RATE * sec)) / RATE


def noise(sec):
	return rng.uniform(-1.0, 1.0, int(RATE * sec))


def lowpass_fast(x, cutoff):
	"""Passe-bas par moyenne glissante (rapide pour les longs bruits)."""
	n = max(1, int(RATE / (cutoff * 2.0)))
	k = np.ones(n) / n
	return np.convolve(np.convolve(x, k, mode="same"), k, mode="same")


def highpass_fast(x, cutoff):
	return x - lowpass_fast(x, cutoff)


def bandpass(x, lo, hi):
	return highpass_fast(lowpass_fast(x, hi), lo)


def env_ad(n, attack, decay):
	t = np.arange(n) / RATE
	return np.minimum(1.0, t / max(attack, 1e-4)) * np.exp(-t / max(decay, 1e-4))


def normalize(x, peak=0.85):
	m = np.max(np.abs(x))
	return x * (peak / m) if m > 0 else x


def loopify(x, fade=0.5):
	"""Fond la fin dans le début : la boucle n'a pas de couture."""
	n = int(RATE * fade)
	head = x[:n].copy()
	tail = x[-n:].copy()
	w = np.linspace(0.0, 1.0, n)
	x = x[:-n].copy()
	x[:n] = head * w + tail * (1.0 - w)
	return x


def save(name, x, peak=0.85):
	os.makedirs(OUT, exist_ok=True)
	x = normalize(np.asarray(x, dtype=np.float64), peak)
	data = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
	with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
		f.setnchannels(1)
		f.setsampwidth(2)
		f.setframerate(RATE)
		f.writeframes(data)
	print(name, round(len(x) / RATE, 2), "s")


# ————————————————————————— Moteurs —————————————————————————

def splash(sec):
	"""Une grosse masse tombe à l'eau : gerbe grave, puis retombées et bulles."""
	t = t_axis(sec)
	body = lowpass_fast(noise(sec), 700) * np.exp(-t * 4.0) * np.minimum(1.0, t / 0.02)
	rain = (noise(sec) - lowpass_fast(noise(sec), 2500)) * 0.25 * np.exp(-((t - 0.45) / 0.3) ** 2)
	thump = 0.9 * np.sin(2 * np.pi * (70 - 25 * t) * t) * np.exp(-t * 9.0)
	return body * 3.0 + rain + thump


def engine(f0, sec, rough, cyl_harm):
	"""Moteur au ralenti à f0 Hz (explosions) : impulsions filtrées + harmoniques ; le jeu change la hauteur."""
	t = t_axis(sec)
	x = np.zeros_like(t)
	# Harmoniques de l'allumage, légèrement instables.
	wob = 1.0 + 0.012 * np.sin(2 * np.pi * 3.1 * t) + 0.006 * np.sin(2 * np.pi * 7.3 * t)
	phase = 2 * np.pi * f0 * np.cumsum(wob) / RATE
	for k, a in enumerate(cyl_harm, start=1):
		x += a * np.sin(k * phase + k * 0.7)
	# Grain : bruit modulé par le cycle du moteur.
	pulse = (0.5 + 0.5 * np.sin(phase)) ** 3
	x += rough * lowpass_fast(noise(sec), 900) * pulse * 3.0
	x += 0.25 * lowpass_fast(noise(sec), 160)
	return loopify(x, 0.25)


def whine(sec):
	"""Trottinette électrique : sifflement de moteur + roulement."""
	t = t_axis(sec)
	x = 0.5 * np.sin(2 * np.pi * 420 * t) + 0.25 * np.sin(2 * np.pi * 840 * t) + 0.12 * np.sin(2 * np.pi * 1260 * t)
	x *= 0.8 + 0.2 * np.sin(2 * np.pi * 5 * t)
	x += 0.5 * lowpass_fast(noise(sec), 300)
	return loopify(x, 0.2)


def freewheel(sec):
	"""Vélo : cliquetis de la roue libre + souffle des pneus."""
	x = 0.35 * lowpass_fast(noise(sec), 400)
	n = len(x)
	step = int(RATE / 16)
	for i in range(0, n - 200, step):
		click = env_ad(200, 0.0005, 0.004) * np.sin(2 * np.pi * 3200 * np.arange(200) / RATE)
		x[i:i + 200] += 0.6 * click
	return loopify(x, 0.1)


def skid(sec):
	"""Crissement de pneus : bruit en bande haute + sifflement qui oscille."""
	t = t_axis(sec)
	x = bandpass(noise(sec), 900, 3500)
	f = 1650 + 140 * np.sin(2 * np.pi * 2.3 * t) + 60 * np.sin(2 * np.pi * 7.1 * t)
	x += 0.8 * np.sin(2 * np.pi * np.cumsum(f) / RATE) * (0.7 + 0.3 * np.sin(2 * np.pi * 11 * t))
	return loopify(x, 0.15)


def wet_tires(sec):
	"""Pneus sur route mouillée : chuintement."""
	x = bandpass(noise(sec), 1200, 6000) + 0.4 * lowpass_fast(noise(sec), 500)
	return loopify(x, 0.2)


# ————————————————————————— Pas —————————————————————————

def step(kind, seed):
	r = np.random.default_rng(seed)
	sec = 0.22
	n = int(RATE * sec)
	t = np.arange(n) / RATE
	nz = r.uniform(-1, 1, n)
	if kind == "stone":
		x = highpass_fast(nz, 700) * env_ad(n, 0.001, 0.025) + 0.5 * np.sin(2 * np.pi * 180 * t) * env_ad(n, 0.001, 0.02)
	elif kind == "asphalt":
		x = bandpass(nz, 400, 2500) * env_ad(n, 0.002, 0.04) + 0.3 * lowpass_fast(nz, 200) * env_ad(n, 0.002, 0.03)
	elif kind == "grass":
		x = highpass_fast(nz, 1800) * env_ad(n, 0.012, 0.06) * (0.6 + 0.4 * r.uniform(0, 1, n))
	elif kind == "sand":
		x = bandpass(nz, 300, 1800) * env_ad(n, 0.02, 0.07)
	elif kind == "wood":
		x = 0.9 * np.sin(2 * np.pi * (230 - 300 * t) * t) * env_ad(n, 0.001, 0.05) + 0.3 * bandpass(nz, 500, 3000) * env_ad(n, 0.001, 0.02)
	elif kind == "tile":
		x = 0.7 * np.sin(2 * np.pi * 1450 * t) * env_ad(n, 0.0005, 0.012) + highpass_fast(nz, 1500) * env_ad(n, 0.0005, 0.015)
	else:  # flaque
		x = bandpass(nz, 600, 5000) * env_ad(n, 0.003, 0.08)
		x += 0.4 * np.sin(2 * np.pi * (900 + 1400 * t) * t) * env_ad(n, 0.01, 0.05)
	return x


# ————————————————————————— Ambiances —————————————————————————

def seagull(n_samples):
	"""Cri de mouette : « kii-ow » en glissando, voix nasillarde (harmoniques)."""
	sec = n_samples / RATE
	t = np.arange(n_samples) / RATE
	f = 1500 + 900 * np.exp(-((t - sec * 0.25) / (sec * 0.2)) ** 2) - 500 * (t / sec)
	ph = 2 * np.pi * np.cumsum(f) / RATE
	x = np.sin(ph) + 0.6 * np.sin(2 * ph) + 0.35 * np.sin(3 * ph) + 0.2 * np.sin(4 * ph)
	return x * np.sin(np.pi * t / sec) ** 1.5


def chirp(n_samples, f_hi, f_lo):
	t = np.arange(n_samples) / RATE
	sec = n_samples / RATE
	f = f_hi + (f_lo - f_hi) * (t / sec)
	ph = 2 * np.pi * np.cumsum(f) / RATE
	return np.sin(ph) * np.sin(np.pi * t / sec) ** 2


def place(x, y, at):
	end = min(len(x), at + len(y))
	x[at:end] += y[:end - at]


def amb_city(sec):
	"""Ville de jour : grondement lointain de la circulation + brouhaha de voix + quelques bruits."""
	t = t_axis(sec)
	rumble = lowpass_fast(noise(sec), 120) * (0.8 + 0.2 * np.sin(2 * np.pi * 0.07 * t))
	voices = np.zeros_like(t)
	for k in range(7):
		syll = 0.5 + 0.5 * np.sin(2 * np.pi * (3.5 + k * 0.6) * t + rng.uniform(0, 6))
		amp = 0.5 + 0.5 * np.sin(2 * np.pi * rng.uniform(0.05, 0.2) * t + rng.uniform(0, 6))
		voices += bandpass(noise(sec), 250 + k * 40, 1100 + k * 60) * syll ** 2 * amp
	x = 1.6 * rumble + 0.35 * voices
	# Un scooter qui passe au loin, des pas, une porte.
	for at in rng.uniform(0.5, sec - 3, 3):
		n = int(RATE * 2.5)
		tt = np.arange(n) / RATE
		f = 95 + 25 * np.sin(np.pi * tt / 2.5)
		s = np.sin(2 * np.pi * np.cumsum(f) / RATE) + 0.5 * np.sin(4 * np.pi * np.cumsum(f) / RATE)
		place(x, 0.15 * s * np.sin(np.pi * tt / 2.5) ** 2, int(at * RATE))
	return loopify(x, 1.0)


def amb_port(sec):
	"""Port : clapotis contre les quais, cordages qui grincent, mouettes."""
	t = t_axis(sec)
	lap = lowpass_fast(noise(sec), 600)
	lap *= (0.5 + 0.5 * np.sin(2 * np.pi * 0.6 * t + np.sin(2 * np.pi * 0.17 * t) * 2)) ** 2
	x = 1.3 * lap + 0.5 * lowpass_fast(noise(sec), 90)
	for at in rng.uniform(0.3, sec - 1.5, 6):
		n = int(RATE * rng.uniform(0.18, 0.35))
		place(x, 0.06 * seagull(n), int(at * RATE))
	for at in rng.uniform(0.3, sec - 1.5, 3):
		n = int(RATE * 0.6)
		tt = np.arange(n) / RATE
		creak = np.sin(2 * np.pi * np.cumsum(180 + 60 * tt) / RATE) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 34 * tt)))
		place(x, 0.04 * creak * np.sin(np.pi * tt / 0.6), int(at * RATE))
	return loopify(x, 1.0)


def amb_beach(sec):
	"""Plage : vagues qui montent et se retirent, une mouette de temps en temps."""
	t = t_axis(sec)
	x = np.zeros_like(t)
	period = 5.5
	k = 0
	while k * period < sec:
		start = k * period + rng.uniform(-0.4, 0.4)
		n = int(RATE * 5.0)
		tt = np.arange(n) / RATE
		swell = np.minimum(1, tt / 1.4) ** 2 * np.exp(-np.maximum(0, tt - 1.6) / 1.1)
		wave_ = bandpass(noise(5.0), 200, 2600) * swell + 0.6 * lowpass_fast(noise(5.0), 250) * swell
		place(x, wave_, max(0, int(start * RATE)))
		k += 1
	for at in rng.uniform(0.3, sec - 1.0, 2):
		place(x, 0.04 * seagull(int(RATE * 0.3)), int(at * RATE))
	return loopify(x, 1.0)


def amb_birds(sec):
	"""Jardin des Hauts-Pralines : oiseaux, feuillage, fontaine au loin."""
	t = t_axis(sec)
	x = 0.25 * bandpass(noise(sec), 2500, 7000) * (0.5 + 0.5 * np.sin(2 * np.pi * 0.3 * t)) ** 2
	x += 0.25 * bandpass(noise(sec), 400, 2000)
	for at in rng.uniform(0.2, sec - 0.6, 26):
		song = np.zeros(int(RATE * 0.6))
		for j in range(rng.integers(2, 6)):
			n = int(RATE * rng.uniform(0.04, 0.09))
			hi = rng.uniform(2800, 5200)
			place(song, chirp(n, hi, hi * rng.uniform(0.6, 1.2)), int(j * RATE * 0.1))
		place(x, 0.18 * song, int(at * RATE))
	return loopify(x, 1.0)


def amb_industry(sec):
	"""Zone Biscuit : ronronnement de la biscuiterie, ventilations, coups métalliques au loin."""
	t = t_axis(sec)
	x = 0.6 * np.sin(2 * np.pi * 50 * t) + 0.3 * np.sin(2 * np.pi * 100 * t) + 0.15 * np.sin(2 * np.pi * 150 * t)
	x *= 0.8 + 0.2 * np.sin(2 * np.pi * 0.25 * t)
	x += 1.2 * lowpass_fast(noise(sec), 300) + 0.3 * bandpass(noise(sec), 800, 3000)
	for at in rng.uniform(0.2, sec - 1.0, 7):
		n = int(RATE * 0.8)
		tt = np.arange(n) / RATE
		clank = (np.sin(2 * np.pi * 620 * tt) + 0.6 * np.sin(2 * np.pi * 1310 * tt)) * env_ad(n, 0.001, 0.12)
		place(x, 0.25 * clank, int(at * RATE))
	return loopify(x, 1.0)


def amb_night(sec):
	"""Nuit d'été : grillons, cigales lointaines, ville assoupie."""
	t = t_axis(sec)
	x = 0.8 * lowpass_fast(noise(sec), 100)
	for k in range(5):
		f = rng.uniform(4200, 5200)
		rate = rng.uniform(14, 22)
		chirps = (np.sin(2 * np.pi * rate * t + rng.uniform(0, 6)) > 0.55).astype(float)
		chirps = lowpass_fast(chirps, 300)
		groups = (np.sin(2 * np.pi * rng.uniform(0.3, 0.6) * t + rng.uniform(0, 6)) > -0.2).astype(float)
		x += 0.12 * np.sin(2 * np.pi * f * t) * chirps * lowpass_fast(groups, 4)
	return loopify(x, 1.0)


def amb_indoor(sec):
	"""Boutique : ronron d'une vitrine réfrigérée, néon, petite rumeur de la rue."""
	t = t_axis(sec)
	x = 0.5 * np.sin(2 * np.pi * 100 * t) + 0.2 * np.sin(2 * np.pi * 200 * t) + 0.1 * np.sin(2 * np.pi * 120 * t)
	x += 0.8 * lowpass_fast(noise(sec), 200) + 0.06 * np.sin(2 * np.pi * 1000 * t)
	return loopify(x, 1.0)


def rain(sec):
	"""Pluie : chuintement large + gouttes sur les toits et dans les flaques."""
	x = 1.2 * bandpass(noise(sec), 500, 7000) + 0.5 * lowpass_fast(noise(sec), 400)
	n_drops = int(sec * 90)
	for at in rng.uniform(0, sec - 0.05, n_drops):
		n = int(RATE * 0.03)
		tt = np.arange(n) / RATE
		f = rng.uniform(1500, 4200)
		place(x, 0.35 * np.sin(2 * np.pi * f * tt) * env_ad(n, 0.0005, 0.006), int(at * RATE))
	return loopify(x, 0.8)


def wind(sec):
	"""Vent : souffle qui enfle et retombe, sifflement léger."""
	t = t_axis(sec)
	gust = 0.55 + 0.45 * np.sin(2 * np.pi * 0.11 * t) * np.sin(2 * np.pi * 0.047 * t + 1)
	x = lowpass_fast(noise(sec), 500) * gust * 2.0
	x += 0.15 * bandpass(noise(sec), 1500, 2200) * gust ** 3
	return loopify(x, 1.5)


def thunder(sec):
	"""Tonnerre : craquement puis roulement grave qui s'éloigne."""
	n = int(RATE * sec)
	t = np.arange(n) / RATE
	crack = highpass_fast(noise(sec), 800) * env_ad(n, 0.003, 0.15)
	roll = lowpass_fast(noise(sec), 140) * (np.minimum(1, t / 0.3) * np.exp(-t / 1.6)) * (1 + 0.5 * np.sin(2 * np.pi * 1.3 * t))
	return 0.5 * crack + 3.0 * roll


def door_bell():
	"""Clochette de la porte d'une boutique."""
	n = int(RATE * 0.9)
	t = np.arange(n) / RATE
	x = np.zeros(n)
	for k, (f, d) in enumerate([(2093, 0.35), (2637, 0.3)]):
		at = int(k * RATE * 0.09)
		m = n - at
		tt = np.arange(m) / RATE
		x[at:] += (np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(2 * np.pi * f * 2.76 * tt)) * np.exp(-tt / d)
	return x


def door_swing():
	"""Porte vitrée qui s'ouvre : souffle + petit choc."""
	n = int(RATE * 0.35)
	t = np.arange(n) / RATE
	x = bandpass(noise(0.35), 300, 1500) * np.sin(np.pi * t / 0.35) ** 2 * 0.5
	x += 0.5 * np.sin(2 * np.pi * 160 * t) * env_ad(n, 0.002, 0.03)
	return x


# ————————————————————————— Le port (étape 21) —————————————————————————

def amb_docks(sec):
	"""Port de commerce au travail : moteurs des grues, groupes électrogènes, chaînes, chocs de tôle au loin."""
	t = t_axis(sec)
	x = 0.5 * np.sin(2 * np.pi * 41 * t) + 0.35 * np.sin(2 * np.pi * 82 * t + 0.6) + 0.2 * np.sin(2 * np.pi * 123 * t)
	x *= 0.75 + 0.25 * np.sin(2 * np.pi * 0.21 * t)
	hum = np.sin(2 * np.pi * np.cumsum(210 + 26 * np.sin(2 * np.pi * 0.14 * t)) / RATE)
	x += 0.16 * hum * (0.5 + 0.5 * np.sin(2 * np.pi * 0.14 * t + 1.0)) + 1.0 * lowpass_fast(noise(sec), 260)
	for at in rng.uniform(0.3, sec - 1.6, 5):
		place(x, rng.uniform(0.12, 0.3) * clank(0.9, rng.uniform(0.8, 1.2)), int(at * RATE))
	for at in rng.uniform(0.3, sec - 1.8, 3):
		# Une chaîne qui file : une volée de petits tintements.
		for k in range(14):
			n = int(RATE * 0.06)
			tt = np.arange(n) / RATE
			ring = np.sin(2 * np.pi * rng.uniform(1700, 3100) * tt) * np.exp(-tt / 0.012)
			place(x, 0.09 * ring, int((at + k * 0.055 + rng.uniform(0, 0.015)) * RATE))
	return loopify(x, 1.0)


def clank(sec, pitch=1.0):
	"""Conteneur ou palette qui touche : choc grave et tôle qui résonne."""
	n = int(RATE * sec)
	t = np.arange(n) / RATE
	x = 1.0 * np.sin(2 * np.pi * 74 * pitch * t) * np.exp(-t / 0.09)
	for f, a, d in [(212, 0.5, 0.2), (347, 0.4, 0.16), (563, 0.28, 0.12), (911, 0.16, 0.08)]:
		x += a * np.sin(2 * np.pi * f * pitch * t) * np.exp(-t / d)
	x += 0.5 * lowpass_fast(rng.uniform(-1, 1, n), 1800) * np.exp(-t / 0.03)
	return x * np.minimum(1.0, t / 0.002)


def port_horn(sec):
	"""Sirène du port : deux notes graves qui montent et retombent doucement."""
	t = t_axis(sec)
	x = np.zeros(len(t))
	for f, a in [(98.0, 1.0), (130.8, 0.7)]:
		for k in range(1, 7):
			x += a / k ** 1.2 * np.sin(2 * np.pi * f * k * t * (1.0 + 0.0008 * np.sin(2 * np.pi * 4.0 * t)))
	env = np.minimum(1.0, t / 0.25) * np.minimum(1.0, (sec - t) / 0.7)
	return (x + 0.25 * lowpass_fast(noise(sec), 700)) * env


def port_forks():
	"""Vérins des fourches : sifflement hydraulique et cliquetis de chaîne."""
	n = int(RATE * 0.6)
	t = np.arange(n) / RATE
	x = 0.5 * bandpass(noise(0.6), 500, 2600)[:n] + 0.35 * np.sin(2 * np.pi * np.cumsum(230 + 190 * t) / RATE)
	return x * np.sin(np.pi * np.minimum(1.0, t / 0.6)) ** 0.7


def port_beep():
	"""Bip de recul d'un chariot élévateur."""
	n = int(RATE * 0.32)
	t = np.arange(n) / RATE
	x = np.sin(2 * np.pi * 1180 * t) + 0.25 * np.sin(2 * np.pi * 2360 * t)
	return x * np.minimum(1.0, t / 0.008) * np.minimum(1.0, (0.32 - t) / 0.02)


def amb_cicadas(sec):
	"""Garrigue en plein soleil : trois cigales qui se répondent, vent léger dans les pins."""
	t = t_axis(sec)
	x = 0.35 * bandpass(noise(sec), 300, 1800) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.17 * t))
	for f, rate, slow in [(4300, 11.0, 0.13), (5100, 13.5, 0.21), (3700, 9.0, 0.09)]:
		grain = bandpass(noise(sec), f - 700, f + 900)
		beat = np.clip(np.sin(2 * np.pi * rate * t), 0, 1) ** 1.5
		x += 0.75 * grain * beat * (0.45 + 0.55 * np.sin(2 * np.pi * slow * t + f) ** 2)
	return loopify(x, 1.0)


def voice(sec, pitch, formants, rough=0.0):
	"""Gorge simple : dents de scie à la hauteur donnée (tableau), colorée par des résonances (Hz, largeur, force)."""
	n = int(RATE * sec)
	ph = np.cumsum(np.resize(pitch, n)) / RATE
	src = 2.0 * (ph % 1.0) - 1.0 + rough * noise(sec)[:n]
	x = np.zeros(n)
	for f, w, a in formants:
		x += a * bandpass(src, max(40, f - w), f + w)[:n]
	return x


def bark():
	out = np.zeros(int(RATE * 0.62))
	for k, at in enumerate([0.0, 0.3]):
		n = int(RATE * 0.2)
		t = np.arange(n) / RATE
		p = 210 + 190 * np.exp(-((t - 0.05) / 0.045) ** 2) - 20 * k
		place(out, voice(0.2, p, [(620, 260, 1.0), (1500, 500, 0.7), (260, 120, 0.5)], 0.7) * env_ad(n, 0.008, 0.06), int(at * RATE))
	return out


def dog_whine():
	n = int(RATE * 0.7)
	t = np.arange(n) / RATE
	f = 1250 + 380 * np.sin(2 * np.pi * 3.2 * t) - 350 * t
	ph = 2 * np.pi * np.cumsum(f) / RATE
	return (np.sin(ph) + 0.35 * np.sin(2 * ph)) * np.sin(np.pi * t / 0.7) ** 0.8


def bleat():
	n = int(RATE * 0.95)
	t = np.arange(n) / RATE
	p = 285 - 40 * t + 14 * np.sin(2 * np.pi * 9.5 * t)
	x = voice(0.95, p, [(720, 240, 1.0), (1750, 400, 0.6), (2700, 500, 0.25)], 0.12)
	return x * (0.62 + 0.38 * np.sin(2 * np.pi * 9.5 * t)) * np.minimum(1.0, t / 0.05) * np.minimum(1.0, (0.95 - t) / 0.25)


def hen():
	out = np.zeros(int(RATE * 1.1))
	for at, up in [(0.0, 0), (0.2, 0), (0.38, 0), (0.6, 1)]:
		d = 0.3 if up else 0.1
		n = int(RATE * d)
		t = np.arange(n) / RATE
		p = (430 + 260 * np.sin(np.pi * t / d)) if up else (390 + 60 * np.sin(np.pi * t / d))
		place(out, voice(d, p, [(980, 300, 1.0), (2100, 500, 0.5)], 0.15) * np.sin(np.pi * t / d) ** 0.8 * (1.0 if up else 0.6), int(at * RATE))
	return out


def rooster():
	out = np.zeros(int(RATE * 2.1))
	for at, d, a, b in [(0.0, 0.2, 520, 640), (0.26, 0.16, 640, 700), (0.46, 0.3, 700, 860), (0.8, 1.15, 880, 520)]:
		n = int(RATE * d)
		t = np.arange(n) / RATE
		p = a + (b - a) * (t / d) ** 1.4 + 12 * np.sin(2 * np.pi * 17 * t)
		place(out, voice(d, p, [(1100, 350, 1.0), (2300, 600, 0.6), (3400, 600, 0.2)], 0.1) * np.minimum(1.0, t / 0.02) * np.minimum(1.0, (d - t) / (0.06 if d < 0.5 else 0.5)), int(at * RATE))
	return out


def church_bell(sec):
	"""La cloche du village : partiels d'une cloche de bronze, qui s'éteignent chacun à leur vitesse."""
	t = t_axis(sec)
	x = np.zeros(len(t))
	for r, a, d in [(0.5, 0.6, 2.2), (1.0, 1.0, 1.5), (1.19, 0.7, 1.1), (1.5, 0.45, 0.9), (2.0, 0.6, 0.7), (2.52, 0.3, 0.4), (3.01, 0.25, 0.3)]:
		x += a * np.sin(2 * np.pi * 392 * r * t) * np.exp(-t / d)
	x[:200] += 0.4 * noise(1.0)[:200]
	return x * np.minimum(1.0, (sec - t) / 0.3)


def dig(sec):
	"""Terre grattée : deux coups secs et des mottes qui retombent."""
	n = int(RATE * sec)
	x = np.zeros(n)
	for at in [0.0, 0.24]:
		m = int(RATE * 0.24)
		place(x, bandpass(noise(0.24), 500, 3200)[:m] * env_ad(m, 0.03, 0.07), int(at * RATE))
	x += 0.35 * bandpass(noise(sec), 250, 1200)[:n] * env_ad(n, 0.25, 0.15)
	return x


def bus_door():
	"""Portes du bus : souffle d'air comprimé, puis petit choc sourd."""
	n = int(RATE * 0.8)
	t = np.arange(n) / RATE
	x = bandpass(noise(0.8), 1800, 6500) * np.exp(-t / 0.16) * np.minimum(1.0, t / 0.01) * 0.8
	x += bandpass(noise(0.8), 250, 900) * np.exp(-((t - 0.45) / 0.12) ** 2) * 0.25
	k = int(RATE * 0.62)
	tt = t[: n - k]
	x[k:] += 0.6 * np.sin(2 * np.pi * 95 * tt) * np.exp(-tt / 0.04)
	return x


def bus_bell():
	"""« Arrêt demandé » : deux notes claires."""
	n = int(RATE * 0.9)
	t = np.arange(n) / RATE
	x = np.zeros(n)
	for f, at in ((988, 0.0), (784, 0.2)):
		k = int(at * RATE)
		tt = t[: n - k]
		x[k:] += (np.sin(2 * np.pi * f * tt) + 0.25 * np.sin(2 * np.pi * f * 2.01 * tt)) * np.exp(-tt / 0.22)
	return x


# ————————————————————————— Musique (étape 20) —————————————————————————
# Deux boucles jouées sur la piste « Musique » : une flânerie méditerranéenne (cordes pincées,
# basse ronde, nappe d'accordéon, petit shaker) et une poursuite (basse qui court, batterie,
# ostinato tendu). Accords et mélodie écrits ici ; rien de repris.

NOTE = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}


def hz(name, octave):
	return 440.0 * 2.0 ** ((NOTE[name] + 12 * (octave + 1) - 69) / 12.0)


def pluck(f, sec, bright=0.5, decay=0.996, seed=0):
	"""Corde pincée (Karplus-Strong)."""
	n = int(RATE * sec)
	period = max(2, int(RATE / f))
	r = np.random.default_rng(seed)
	buf = r.uniform(-1.0, 1.0, period)
	buf = bright * buf + (1.0 - bright) * np.convolve(buf, np.ones(3) / 3.0, mode="same")
	out = np.zeros(n)
	out[:period] = buf[: min(period, n)]
	for i in range(period, n):
		out[i] = decay * 0.5 * (out[i - period] + out[i - period - 1])
	return out * env_ad(n, 0.002, sec * 0.6)


def bass_note(f, sec):
	t = t_axis(sec)
	x = np.sin(2 * np.pi * f * t) + 0.25 * np.sin(4 * np.pi * f * t)
	return x * env_ad(len(t), 0.01, sec * 0.5)


def pad(freqs, sec):
	"""Nappe d'accordéon : dents de scie un peu désaccordées, adoucies, qui respirent."""
	t = t_axis(sec)
	x = np.zeros(len(t))
	for f in freqs:
		for det in (0.997, 1.003):
			ph = (f * det * t) % 1.0
			x += 2.0 * ph - 1.0
	x = lowpass_fast(x, 1400.0)
	x *= 0.75 + 0.25 * np.sin(2 * np.pi * 5.2 * t)
	n = len(t)
	e = np.minimum(1.0, t / 0.15) * np.minimum(1.0, (sec - t) / 0.2)
	return x * e / max(1, len(freqs))


def kick(sec=0.35):
	t = t_axis(sec)
	f = 50.0 + 90.0 * np.exp(-t * 30.0)
	return np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * 9.0)


def snare(sec=0.22):
	n = int(RATE * sec)
	t = t_axis(sec)
	return (bandpass(noise(sec), 900, 6000) * 0.9 + np.sin(2 * np.pi * 190 * t) * 0.4) * env_ad(n, 0.001, 0.06)


def shaker(sec=0.08):
	n = int(RATE * sec)
	return highpass_fast(noise(sec), 5000) * env_ad(n, 0.004, 0.02)


def song(bpm, bars, chords, parts, seed):
	"""chords : un accord par mesure [(note, octave), ...] ; parts(x, beat, bar, chord, add) remplit x."""
	beat = 60.0 / bpm
	sec = beat * 4 * bars + 0.6
	x = np.zeros(int(RATE * sec))

	def add(sig, at, gain):
		i = int(at * RATE)
		j = min(len(x), i + len(sig))
		if i < len(x):
			x[i:j] += sig[: j - i] * gain

	r = np.random.default_rng(seed)
	for b in range(bars):
		parts(beat, b, chords[b % len(chords)], add, r)
	return loopify(x, 0.6)


def music_calm():
	# La mineur → ré mineur → sol → do, puis fa → mi (couleur andalouse), 92 battements par minute.
	chords = [[("A", 2), ("C", 3), ("E", 3)], [("D", 2), ("F", 3), ("A", 3)], [("G", 2), ("B", 2), ("D", 3)],
		[("C", 2), ("E", 3), ("G", 3)], [("F", 2), ("A", 2), ("C", 3)], [("E", 2), ("G#", 2), ("B", 2)],
		[("A", 2), ("C", 3), ("E", 3)], [("E", 2), ("G#", 2), ("B", 2)]]
	scale = [("A", 4), ("B", 4), ("C", 5), ("D", 5), ("E", 5), ("F", 5), ("G#", 4), ("A", 5)]

	def parts(beat, b, chord, add, r):
		t0 = b * 4 * beat
		root = chord[0]
		add(bass_note(hz(*root), beat * 1.6), t0, 0.5)
		add(bass_note(hz(*chord[2]) / 2.0, beat * 1.2), t0 + 2 * beat, 0.35)
		add(pad([hz(n, o + 1) for n, o in chord], beat * 4), t0, 0.16)
		# Arpège de guitare : croches, motif montant et descendant.
		order = [0, 1, 2, 1, 2, 1, 0, 1]
		for k in range(8):
			n, o = chord[order[k]]
			add(pluck(hz(n, o + 1), beat * 1.2, 0.4, 0.995, seed=b * 8 + k), t0 + k * beat / 2.0, 0.32)
		for k in range(8):
			add(shaker(), t0 + k * beat / 2.0 + (0.02 if k % 2 else 0.0), 0.08 if k % 2 else 0.13)
		# Mélodie de mandoline (une mesure sur deux), notes de la gamme, trémolo léger.
		if b % 2 == 1:
			steps = [0, 1.5, 2, 3]
			for st in steps:
				n, o = scale[int(r.integers(0, len(scale)))]
				f = hz(n, o)
				tone = pluck(f, beat * 1.4, 0.7, 0.997, seed=1000 + b * 4 + int(st * 2))
				tr = 0.8 + 0.2 * np.sin(2 * np.pi * 11.0 * t_axis(beat * 1.4))
				add(tone * tr, t0 + st * beat, 0.3)

	return song(92, 16, chords, parts, 77)


def music_chase():
	chords = [[("A", 1), ("C", 2), ("E", 2)], [("F", 1), ("A", 1), ("C", 2)], [("G", 1), ("B", 1), ("D", 2)],
		[("E", 1), ("G#", 1), ("B", 1)]]

	def parts(beat, b, chord, add, r):
		t0 = b * 4 * beat
		root = hz(*chord[0])
		for k in range(8):
			# Basse qui court en croches, octave sur les temps faibles.
			add(bass_note(root * (2.0 if k % 2 else 1.0), beat * 0.45), t0 + k * beat / 2.0, 0.42)
			add(shaker(0.05), t0 + k * beat / 2.0, 0.12)
		for k in (0, 2):
			add(kick(), t0 + k * beat, 0.8)
		add(kick(), t0 + 2.5 * beat, 0.5)
		for k in (1, 3):
			add(snare(), t0 + k * beat, 0.45)
		# Ostinato pincé, court et sec, sur la quinte et l'octave.
		for k in range(16):
			n, o = chord[[0, 2, 1, 2][k % 4]]
			add(pluck(hz(n, o + 2), beat * 0.3, 0.8, 0.99, seed=500 + b * 16 + k), t0 + k * beat / 4.0, 0.16)
		if b % 4 == 3:
			add(pad([hz(n, o + 2) for n, o in chord], beat * 4), t0, 0.12)

	return song(138, 16, chords, parts, 99)


def main():
	save("engine_car", engine(38.0, 1.6, 0.35, [1.0, 0.55, 0.4, 0.22, 0.12, 0.08]), 0.8)
	save("engine_diesel", engine(30.0, 1.6, 0.6, [1.0, 0.75, 0.5, 0.4, 0.25, 0.2]), 0.8)
	save("engine_sport", engine(46.0, 1.6, 0.25, [1.0, 0.35, 0.55, 0.2, 0.25, 0.1]), 0.8)
	save("engine_whine", whine(1.2), 0.6)
	save("bike_freewheel", freewheel(1.0), 0.6)
	save("tire_skid", skid(1.2), 0.7)
	save("tire_wet", wet_tires(1.5), 0.6)
	for k, kind in enumerate(["stone", "asphalt", "grass", "sand", "wood", "tile", "puddle"]):
		for v in range(3):
			save("step_%s_%d" % (kind, v), step(kind, 100 + k * 10 + v), 0.8)
	save("amb_city", amb_city(14.0), 0.7)
	save("amb_port", amb_port(14.0), 0.7)
	save("amb_beach", amb_beach(16.5), 0.7)
	save("amb_birds", amb_birds(12.0), 0.6)
	save("amb_industry", amb_industry(12.0), 0.6)
	save("amb_night", amb_night(12.0), 0.6)
	save("amb_indoor", amb_indoor(6.0), 0.5)
	save("rain", rain(8.0), 0.7)
	save("wind", wind(14.0), 0.7)
	save("thunder", thunder(4.5), 0.95)
	save("door_bell", door_bell(), 0.6)
	save("door_swing", door_swing(), 0.6)
	# Le port reste en dernier : le hasard des autres sons ne change pas.
	save("amb_docks", amb_docks(13.0), 0.7)
	save("port_clank", clank(0.9), 0.8)
	save("port_horn", port_horn(2.6), 0.8)
	save("port_forks", port_forks(), 0.6)
	save("port_beep", port_beep(), 0.45)
	save("engine_boat", engine(52.0, 1.6, 0.5, [0.7, 0.9, 0.35, 0.5, 0.2, 0.25]), 0.8)
	save("splash", splash(1.6), 0.8)
	# La campagne (étape 23).
	save("amb_cicadas", amb_cicadas(12.0), 0.6)
	save("engine_tractor", engine(19.0, 1.6, 0.8, [1.0, 0.9, 0.7, 0.45, 0.4, 0.3]), 0.8)
	save("bark", bark(), 0.8)
	save("whine", dog_whine(), 0.7)
	save("bleat", bleat(), 0.7)
	save("hen", hen(), 0.6)
	save("rooster", rooster(), 0.8)
	save("bell", church_bell(3.6), 0.8)
	save("dig", dig(0.7), 0.7)
	save("bus_door", bus_door(), 0.6)
	save("bus_bell", bus_bell(), 0.5)
	save("music_calm", music_calm(), 0.7)
	save("music_chase", music_chase(), 0.7)


if __name__ == "__main__":
	sys.exit(main())
