"""Sons de l'étape 41, lots D à F, fabriqués par calcul (rien d'enregistré ni de repris) : la réception de la bastide, le
casino, la boîte de nuit, la gare et son train, la pompe à essence, les motos et le jet-ski. Les sons en boucle finissent
comme ils commencent. Lancer : python3 tools/audio/make_place_sounds.py [nom…]"""
import sys

import numpy as np

import make_sounds as ms

RATE = ms.RATE
rng = np.random.default_rng(4141)


def ring(freqs, sec, decay):
	t = np.arange(int(RATE * sec)) / RATE
	x = np.zeros(len(t))
	for i, (f, a) in enumerate(freqs):
		x += a * np.sin(2 * np.pi * f * t + i) * np.exp(-t / (decay / (1 + i * 0.35)))
	return x


def put(out, x, at):
	i = int(at * RATE)
	n = min(len(x), len(out) - i)
	if n > 0:
		out[i:i + n] += x[:n]


# ————————————————————— La réception —————————————————————

def clink():
	"""Deux coupes qui se touchent."""
	x = ring([(2730, 1.0), (4120, 0.6), (6380, 0.35), (7900, 0.2)], 0.5, 0.16)
	put(x, ring([(2890, 0.7), (4390, 0.4), (6600, 0.2)], 0.45, 0.13), 0.028)
	return x


def cloche_ting():
	"""La cloche d'argent posée sur son plateau : un « ting » grave qui chante."""
	x = ring([(880, 1.0), (1420, 0.7), (2210, 0.45), (3680, 0.25)], 1.1, 0.5)
	x[: int(RATE * 0.006)] += rng.normal(0, 0.6, int(RATE * 0.006))
	return x


def tray_fall():
	"""Un plateau de coupes par terre : la tôle, puis le verre qui n'en finit pas."""
	out = np.zeros(int(RATE * 1.4))
	put(out, ms.clank(0.5, 1.4) * 0.8, 0.0)
	for k in range(26):
		at = 0.02 + abs(rng.normal(0, 0.24))
		f = rng.uniform(2200, 6800)
		put(out, ring([(f, 1.0), (f * 1.52, 0.5), (f * 2.3, 0.25)], 0.22, rng.uniform(0.02, 0.08)) * rng.uniform(0.15, 0.7), at)
	for k in range(7):
		put(out, ring([(1240, 0.6), (1980, 0.4)], 0.2, 0.05) * (0.5 - 0.06 * k), 0.5 + 0.1 * k * (1 - 0.06 * k))
	return out


def party_murmur():
	"""Vingt personnes qui parlent en même temps, un rire de temps en temps (boucle)."""
	sec = 9.0
	out = np.zeros(int(RATE * sec))
	for who in range(17):
		pitch = rng.uniform(105, 235)
		at = rng.uniform(0, 0.8)
		while at < sec - 0.5:
			for _ in range(rng.integers(3, 9)):
				form = [(rng.uniform(330, 760), 120, 1.0), (rng.uniform(900, 2100), 180, 0.55), (rng.uniform(2300, 2900), 240, 0.2)]
				d = rng.uniform(0.09, 0.19)
				put(out, ms.voice(d, pitch * rng.uniform(0.88, 1.14), form) * rng.uniform(0.12, 0.34), at)
				at += d * rng.uniform(0.95, 1.25)
			at += rng.uniform(0.3, 1.7)
	for k in range(4):
		at, pitch = rng.uniform(0.5, sec - 1.4), rng.uniform(210, 340)
		for j in range(5):
			put(out, ms.voice(0.09, pitch * (1.0 - 0.05 * j), [(650, 130, 1.0), (1500, 180, 0.5), (2600, 240, 0.2)]) * 0.42, at + j * 0.15)
	return ms.loopify(ms.lowpass_fast(out, 2600), 0.7)


# ————————————————————— Le casino —————————————————————

def slot_spin():
	"""Les rouleaux tournent, puis s'arrêtent l'un après l'autre."""
	sec = 1.9
	out = np.zeros(int(RATE * sec))
	at, gap = 0.0, 0.028
	stops = [1.0, 1.35, 1.7]
	while at < 1.7:
		left = sum(1 for s in stops if at < s)
		put(out, ring([(1900 + 160 * left, 0.5), (3100, 0.3)], 0.03, 0.006) * (0.25 + 0.12 * left), at)
		at += gap
	for i, s in enumerate(stops):
		put(out, ms.clank(0.18, 1.9 + 0.2 * i) * 0.8, s)
	return out


def slot_win():
	"""Des pièces plein le bac, et trois notes qui montent."""
	out = np.zeros(int(RATE * 1.9))
	for i, f in enumerate((1046, 1318, 1568, 2093)):
		put(out, ring([(f, 0.8), (f * 2, 0.3), (f * 3, 0.12)], 0.6, 0.25), i * 0.11)
	at = 0.3
	while at < 1.6:
		f = rng.uniform(3200, 5600)
		put(out, ring([(f, 0.5), (f * 1.47, 0.3)], 0.12, 0.03) * rng.uniform(0.3, 0.8), at)
		at += rng.uniform(0.02, 0.06)
	return out


def roulette():
	"""La bille roule dans le cylindre, ralentit, rebondit sur les cases et se pose."""
	sec = 4.2
	n = int(RATE * sec)
	t = np.arange(n) / RATE
	turn = np.cumsum(np.maximum(0.6, 3.6 - t * 1.05)) / RATE
	roll = ms.bandpass(rng.normal(0, 1, n), 700, 3400) * (0.55 + 0.45 * np.sin(2 * np.pi * turn)) * np.clip(1.15 - t / 3.1, 0, 1)
	out = roll * 0.7
	at, gap = 2.75, 0.07
	while at < 3.95:
		put(out, ring([(2400 + rng.uniform(-200, 200), 0.9), (4100, 0.4)], 0.06, 0.012) * (4.1 - at) * 0.6, at)
		gap *= 1.17
		at += gap
	put(out, ring([(1700, 0.8), (3000, 0.3)], 0.08, 0.02) * 0.6, 3.98)
	return out


def chips():
	"""Une pile de jetons qu'on pousse."""
	out = np.zeros(int(RATE * 0.45))
	for k in range(9):
		put(out, ring([(3300 + 90 * k, 0.6), (5200, 0.3)], 0.05, 0.008) * rng.uniform(0.4, 0.9), 0.02 + k * 0.032 + rng.uniform(0, 0.01))
	return out


def card():
	"""Une carte glisse sur le tapis."""
	n = int(RATE * 0.16)
	t = np.arange(n) / RATE
	x = ms.bandpass(rng.normal(0, 1, n), 1500, 7000) * np.sin(np.pi * np.clip(t / 0.13, 0, 1)) ** 2
	put(x, ring([(420, 0.8), (900, 0.3)], 0.04, 0.008), 0.115)
	return x


# ————————————————————— La boîte de nuit —————————————————————

def music_club():
	"""Seize mesures de musique de danse, faites maison : 122 à la minute, basse ronde, accords coupés, une petite montée."""
	bpm, bars = 122, 16
	beat = 60.0 / bpm
	sec = bars * 4 * beat
	out = np.zeros(int(RATE * sec) + RATE)
	kick, snare, shake = ms.kick(0.3), ms.snare(0.2), ms.shaker(0.05)
	roots = [45, 45, 41, 43]
	hz = lambda m: 440.0 * 2 ** ((m - 69) / 12)
	for bar in range(bars):
		b0 = bar * 4 * beat
		r = roots[(bar // 2) % 4]
		fill = bar % 8 == 7
		for q in range(4):
			if not (fill and q > 1):
				put(out, kick * 0.95, b0 + q * beat)
			if q % 2:
				put(out, snare * 0.42, b0 + q * beat)
			put(out, shake * 0.4, b0 + (q + 0.5) * beat)
			for s in range(4):
				put(out, shake * 0.13, b0 + (q + s / 4) * beat)
		# Basse en contretemps.
		for k, (at, m) in enumerate(((0.5, 0), (0.75, 0), (1.5, 0), (2.5, 7), (2.75, 7), (3.5, 10 if bar % 4 == 3 else 0))):
			n = int(RATE * beat * 0.42)
			t = np.arange(n) / RATE
			f = hz(r - 12 + m)
			x = (np.sin(2 * np.pi * f * t) + 0.5 * np.sin(4 * np.pi * f * t) + 0.22 * np.sin(6 * np.pi * f * t)) * np.exp(-t * 5.0) * np.minimum(1, t / 0.006)
			put(out, x * 0.42, b0 + at * beat)
		# Accords coupés, l'aigu s'ouvre au fil des mesures.
		cut = 900 + 2600 * ((bar % 8) / 7.0)
		for at in (0.0, 0.75, 1.5, 2.25, 3.0) if bar >= 4 else (0.0, 1.5, 3.0):
			n = int(RATE * beat * 0.36)
			t = np.arange(n) / RATE
			x = np.zeros(n)
			for m in (r + 12, r + 15, r + 19, r + 22):
				for det in (0.996, 1.004):
					x += 2 * ((hz(m) * det * t) % 1.0) - 1
			x = ms.lowpass_fast(x, cut) * np.exp(-t * 7.0) * np.minimum(1, t / 0.004)
			put(out, x * 0.09, b0 + at * beat)
		if bar >= 8:
			for k, m in enumerate((24, 27, 31, 34, 31, 27, 24, 22)):
				put(out, ms.pluck(hz(r + m), 0.4, 0.6, 0.994, bar * 8 + k) * 0.2, b0 + k * 0.5 * beat)
	n = int(RATE * sec)
	x = out[:n].copy()
	tail = out[n:]
	x[: len(tail)] += tail
	return x


# ————————————————————— La gare —————————————————————

def train_roll():
	"""Le train roule : grondement, et le tac-tac des rails (boucle)."""
	sec = 3.2
	n = int(RATE * sec)
	x = ms.lowpass_fast(rng.normal(0, 1, n), 240) * 2.2 + ms.bandpass(rng.normal(0, 1, n), 500, 1600) * 0.18
	for k in range(4):
		for d in (0.0, 0.13):
			put(x, ms.clank(0.12, 0.7) * 0.55, 0.05 + k * 0.8 + d)
	return ms.loopify(x, 0.3)


def train_horn():
	"""Deux trompes, l'appel de la petite gare."""
	n = int(RATE * 1.5)
	t = np.arange(n) / RATE
	x = np.zeros(n)
	for f in (311.0, 370.0, 466.0):
		for h in range(1, 7):
			x += np.sin(2 * np.pi * f * h * t + h) * 0.6 ** (h - 1)
	env = np.minimum(1, t / 0.05) * np.minimum(1, (1.5 - t) / 0.3)
	return ms.bandpass(x * env, 220, 3200)


def train_brake():
	"""Les freins d'un train à quai : un long crissement qui descend, puis l'air qui s'échappe."""
	sec = 2.8
	n = int(RATE * sec)
	t = np.arange(n) / RATE
	f = 2300 - 500 * np.clip(t / 1.8, 0, 1)
	x = (np.sin(2 * np.pi * np.cumsum(f) / RATE) * 0.3 + np.sin(2 * np.pi * np.cumsum(f * 1.51) / RATE) * 0.15) * np.clip(1.9 - t, 0, 1) * np.minimum(1, t / 0.3)
	x += ms.bandpass(rng.normal(0, 1, n), 1400, 6000) * np.where(t > 1.95, np.exp(-(t - 1.95) * 4.5), 0.0) * 0.8
	return x


def train_whistle():
	"""Le sifflet à vapeur de La Cigale : trois notes soufflées, qui montent un peu puis retombent."""
	n = int(RATE * 1.35)
	t = np.arange(n) / RATE
	bend = 1.0 + 0.035 * np.minimum(1, t / 0.12) - 0.05 * np.clip((t - 1.05) / 0.3, 0, 1)
	x = np.zeros(n)
	for f, a in ((587.0, 1.0), (740.0, 0.8), (880.0, 0.7)):
		w = 2 * np.pi * np.cumsum(f * bend + 5 * np.sin(2 * np.pi * 6 * t)) / RATE
		x += a * (np.sin(w) + 0.22 * np.sin(2 * w) + 0.1 * np.sin(3 * w))
	x = x * 0.4 + ms.bandpass(rng.normal(0, 1, n), 900, 5200) * 0.35
	return x * np.minimum(1, t / 0.05) * np.minimum(1, (1.35 - t) / 0.22)


def train_chuff():
	"""Un coup de piston : la vapeur qui sort par la cheminée."""
	n = int(RATE * 0.3)
	t = np.arange(n) / RATE
	x = ms.bandpass(rng.normal(0, 1, n), 260, 2600) * np.exp(-t * 15) * np.minimum(1, t / 0.012)
	return x + ms.lowpass_fast(rng.normal(0, 1, n), 160) * 1.6 * np.exp(-t * 20)


def station_chime():
	"""Trois notes, le carillon des annonces."""
	out = np.zeros(int(RATE * 1.9))
	for i, f in enumerate((784.0, 987.8, 1174.7)):
		put(out, ring([(f, 0.9), (f * 2, 0.25), (f * 3.01, 0.08)], 1.2, 0.5), i * 0.26)
	return out


def level_bell():
	"""La cloche du passage à niveau (boucle)."""
	out = np.zeros(int(RATE * 1.2))
	for k in range(4):
		put(out, ring([(1245, 0.9), (2490, 0.4), (3400, 0.2)], 0.28, 0.09), k * 0.3)
	return out


# ————————————————————— La station-service —————————————————————

def fuel_pump():
	"""La pompe : un moteur qui ronronne, l'essence qui coule, les litres qui tournent (boucle)."""
	sec = 2.4
	n = int(RATE * sec)
	t = np.arange(n) / RATE
	x = 0.35 * np.sin(2 * np.pi * 100 * t) + 0.2 * np.sin(2 * np.pi * 200 * t + 1) + ms.bandpass(rng.normal(0, 1, n), 400, 1500) * 0.5
	for k in range(12):
		put(x, ring([(1500, 0.5), (2600, 0.3)], 0.03, 0.006) * 0.5, k * 0.2)
	return ms.loopify(x, 0.2)


def fuel_ding():
	return ring([(1568, 1.0), (3136, 0.4), (4700, 0.2)], 0.7, 0.28)


# ————————————————————— Deux-roues à moteur, jet-ski —————————————————————

def air_wrench():
	"""La clé à chocs des stands : l'air siffle, le marteau bat vite, l'écrou cède."""
	sec = 0.36
	n = int(RATE * sec)
	t = np.arange(n) / RATE
	beat = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 31 * t))
	hiss = np.convolve(rng.normal(0, 1, n), np.ones(5) / 5, "same") * 0.5
	motor = np.sign(np.sin(2 * np.pi * (240 + 160 * np.minimum(1, t / 0.12)) * t)) * 0.28
	x = (hiss + motor) * (0.35 + 0.65 * beat) * np.minimum(1, t / 0.015) * np.clip((sec - t) / 0.06, 0, 1)
	put(x, ring([(1180, 0.5), (2760, 0.3)], 0.12, 0.03), 0.29)
	return x


def engine_scooter():
	"""Petit deux-temps : nasillard, un peu enrhumé."""
	return ms.highpass_fast(ms.engine(62, 2.0, 0.5, [0.5, 0.7, 0.8, 0.6, 0.5, 0.35, 0.25]), 120)


def engine_moto():
	"""Gros bicylindre : deux explosions rapprochées, puis un silence."""
	sec = 2.0
	n = int(RATE * sec)
	x = 0.22 * ms.lowpass_fast(rng.normal(0, 1, n), 260)
	at, k = 0.0, 0
	gaps = (0.021, 0.036)
	while at < sec - 0.05:
		m = int(RATE * 0.05)
		t = np.arange(m) / RATE
		b = np.sin(2 * np.pi * 78 * t) * np.exp(-t * 70) + 0.6 * np.sin(2 * np.pi * 156 * t + 0.6) * np.exp(-t * 90) + 0.4 * ms.lowpass_fast(rng.normal(0, 1, m), 1300) * np.exp(-t * 110)
		put(x, b * (1.0 if k % 2 == 0 else 0.82), at)
		at += gaps[k % 2]
		k += 1
	return ms.loopify(x, 0.12)


def engine_jet():
	"""Jet-ski : le moteur et le jet d'eau qui pousse."""
	x = ms.engine(74, 2.0, 0.35, [0.6, 0.7, 0.5, 0.45, 0.3, 0.2])
	w = ms.loopify(ms.bandpass(rng.normal(0, 1, int(RATE * 2.0)), 500, 4200), 0.25)
	n = min(len(x), len(w))
	return x[:n] * 0.8 + w[:n] * 0.35


def moto_kick():
	"""Un coup de kick : le ressort, la toux, puis ça prend."""
	out = np.zeros(int(RATE * 0.8))
	put(out, ms.clank(0.14, 0.9) * 0.6, 0.0)
	for k in range(9):
		m = int(RATE * 0.06)
		t = np.arange(m) / RATE
		put(out, (np.sin(2 * np.pi * 84 * t) + 0.5 * ms.lowpass_fast(rng.normal(0, 1, m), 1200)) * np.exp(-t * 60) * (0.4 + 0.07 * k), 0.13 + 0.09 * k * (1 - 0.035 * k))
	return out


def denied():
	"""Non : deux notes basses, feutrées."""
	out = np.zeros(int(RATE * 0.36))
	for k, f in enumerate((233.0, 185.0)):
		m = int(RATE * 0.16)
		t = np.arange(m) / RATE
		put(out, (np.sin(2 * np.pi * f * t) + 0.35 * np.sin(4 * np.pi * f * t)) * np.exp(-t * 14) * np.minimum(1, t * 200), 0.15 * k)
	return out


def dive_in():
	"""Un plongeon propre : l'eau se referme d'un coup, un « ploc » grave, des bulles."""
	n = int(RATE * 1.1)
	t = np.arange(n) / RATE
	out = ms.lowpass_fast(rng.normal(0, 1, n), 2600) * np.exp(-t * 9) * np.minimum(1, t * 260) * 0.9
	f = 190 - 120 * np.minimum(1, t * 7)
	out += np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * 13) * 1.1
	for k in range(13):
		m = int(RATE * 0.05)
		u = np.arange(m) / RATE
		f0 = rng.uniform(320, 900)
		put(out, np.sin(2 * np.pi * (f0 * u + f0 * 4 * u * u)) * np.exp(-u * 70) * rng.uniform(0.1, 0.3), 0.18 + rng.uniform(0, 0.75))
	return out


def flop():
	"""À plat : une claque sèche, puis toute l'eau qui retombe."""
	n = int(RATE * 1.4)
	t = np.arange(n) / RATE
	out = rng.normal(0, 1, n) * np.exp(-t * 46) * 1.5
	out += ms.lowpass_fast(rng.normal(0, 1, n), 1700) * np.exp(-t * 4.6) * np.minimum(1, t * 60) * 1.3
	out += np.sin(2 * np.pi * 92 * t) * np.exp(-t * 20)
	for k in range(26):
		m = int(RATE * 0.03)
		u = np.arange(m) / RATE
		put(out, np.sin(2 * np.pi * rng.uniform(700, 2200) * u) * np.exp(-u * 130) * rng.uniform(0.05, 0.22), 0.3 + rng.uniform(0, 1.0))
	return out


def paddle():
	"""Un coup de pagaie : la pale entre, tire, ressort en gouttant."""
	n = int(RATE * 0.8)
	t = np.arange(n) / RATE
	body = ms.lowpass_fast(rng.normal(0, 1, n), 1500)
	out = body * (np.exp(-((t - 0.12) / 0.07) ** 2) * 0.8 + np.exp(-((t - 0.34) / 0.12) ** 2) * 0.55)
	for k in range(6):
		m = int(RATE * 0.03)
		u = np.arange(m) / RATE
		put(out, np.sin(2 * np.pi * rng.uniform(900, 1900) * u) * np.exp(-u * 120) * 0.16, 0.5 + 0.04 * k + rng.uniform(0, 0.02))
	return out


def cave_drip():
	"""Une goutte tombe dans la grotte : deux notes d'eau et leur écho."""
	out = np.zeros(int(RATE * 1.9))
	for k, (at, amp) in enumerate(((0.0, 1.0), (0.23, 0.34), (0.47, 0.17), (0.74, 0.08))):
		m = int(RATE * 0.5)
		u = np.arange(m) / RATE
		tone = np.sin(2 * np.pi * (980 * u + 700 * u * u)) * np.exp(-u * 26) + 0.6 * np.sin(2 * np.pi * (1500 * u + 1300 * u * u)) * np.exp(-u * 44)
		put(out, tone * amp * np.minimum(1, u * 900), at)
	return out


def cave_air():
	"""Le souffle de la grotte : un grave qui respire, la mer très loin derrière (boucle)."""
	sec = 8.0
	n = int(RATE * sec)
	t = np.arange(n) / RATE
	k = int(RATE * 1.0)
	low = ms.lowpass_fast(rng.normal(0, 1, n + k), 170)
	low = low / (np.abs(low).max() + 1e-9)
	fade = np.linspace(0, 1, k)
	wave = low[:n].copy()
	wave[:k] = low[:k] * fade + low[n:n + k] * (1 - fade)
	wave *= 0.55 + 0.45 * np.sin(2 * np.pi * t * 2 / sec)
	hum = 0.06 * np.sin(2 * np.pi * 61.5 * t) * (0.6 + 0.4 * np.sin(2 * np.pi * t / sec))
	return wave + hum


def huh():
	"""« Hé ? » : deux voyelles sans mots, la seconde monte."""
	out = np.zeros(int(RATE * 0.5))
	for at, sec, f0, f1 in ((0.0, 0.13, 150, 138), (0.16, 0.24, 148, 232)):
		m = int(RATE * sec)
		u = np.arange(m) / RATE
		f = np.linspace(f0, f1, m)
		ph = 2 * np.pi * np.cumsum(f) / RATE
		tone = sum(np.sin(ph * h) * a for h, a in ((1, 1.0), (2, 0.7), (3, 0.75), (4, 0.5), (5, 0.25), (6, 0.12)))
		put(out, tone * np.minimum(1, u * 60) * np.minimum(1, (sec - u) * 24), at)
	return ms.lowpass_fast(out, 2400)


TABLE = {
	"dive_in": (dive_in, 0.6), "flop": (flop, 0.75), "paddle": (paddle, 0.35), "cave_drip": (cave_drip, 0.35), "cave_air": (cave_air, 0.35), "huh": (huh, 0.45),
	"denied": (denied, 0.45),
	"clink": (clink, 0.4), "cloche_ting": (cloche_ting, 0.45), "tray_fall": (tray_fall, 0.6), "party_murmur": (party_murmur, 0.4),
	"slot_spin": (slot_spin, 0.45), "slot_win": (slot_win, 0.55), "roulette": (roulette, 0.5), "chips": (chips, 0.4), "card": (card, 0.4),
	"music_club": (music_club, 0.6),
	"air_wrench": (air_wrench, 0.45), "train_roll": (train_roll, 0.55), "train_horn": (train_horn, 0.55), "train_whistle": (train_whistle, 0.55), "train_chuff": (train_chuff, 0.5), "train_brake": (train_brake, 0.45), "station_chime": (station_chime, 0.5), "level_bell": (level_bell, 0.45),
	"fuel_pump": (fuel_pump, 0.4), "fuel_ding": (fuel_ding, 0.5),
	"engine_scooter": (engine_scooter, 0.55), "engine_moto": (engine_moto, 0.65), "engine_jet": (engine_jet, 0.55), "moto_kick": (moto_kick, 0.6),
}


if __name__ == "__main__":
	only = set(sys.argv[1:])
	for name, (make, peak) in TABLE.items():
		if not only or name in only:
			ms.save(name, make(), peak)
