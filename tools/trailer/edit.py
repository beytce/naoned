"""Monte une bande-annonce : coupes franches calées sur la musique, son du jeu resynchronisé image par image, titres.
python3 tools/trailer/edit.py montage.json sortie.mp4   (voir cuts/*.json)

Avec "beat" (images par temps de la musique), un plan se donne en temps : "b": 4 ; les coupes ne dérivent pas.
Un plan : {"take": dossier, "from": image, "n": images, "gain": dB du son du jeu, "text": titre, "zoom": [de, à], "pan": [x, y]}
"""
import json
import math
import os
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

W, H, FPS, SR = 1920, 1080, 30, 48000
HERE = os.path.dirname(os.path.abspath(__file__))
FONT = os.path.join(HERE, "../../assets/fonts/Fredoka-SemiBold.ttf")
CREAM = (255, 244, 228)
_font = {}


def font(size):
	return _font.setdefault(size, ImageFont.truetype(FONT, size))


def db(x):
	return 10.0 ** (x / 20.0)


def load_wav(path):
	sr, x = wavfile.read(path)
	x = x.astype(np.float32) / (32768.0 if x.dtype == np.int16 else 2147483648.0 if x.dtype == np.int32 else 1.0)
	if x.ndim == 1:
		x = np.stack([x, x], 1)
	if sr != SR:
		t = np.arange(int(len(x) * SR / sr)) * sr / SR
		x = np.stack([np.interp(t, np.arange(len(x)), x[:, c]) for c in range(2)], 1).astype(np.float32)
	return x


def track_of(take):
	"""Le son de cette prise : fichier et position (images du jeu) de chaque image filmée."""
	d = take
	while not os.path.exists(os.path.join(d, "son.wav")):
		d = os.path.dirname(d)
		if len(d) < 2:
			return None, {}
	marks = {int(k): float(v) for k, v in (l.split() for l in open(os.path.join(take, "son.txt")) if len(l.split()) == 2)}
	return os.path.join(d, "son.wav"), marks


# ————————————————————————— Titres —————————————————————————

def ease(x):
	x = min(1.0, max(0.0, x))
	return 1.0 - (1.0 - x) ** 3


def lay_text(im, spec, i, n):
	"""Une ligne posée en bas à gauche, sans effet : elle entre en trois images et repart avec le plan."""
	a = ease((i - spec.get("in", 4)) / 4.0) * ease((n - spec.get("out", 0) - i) / 3.0 if spec.get("out") else 1.0)
	if a <= 0.0:
		return im
	size = spec.get("size", 62)
	f = font(size)
	layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
	d = ImageDraw.Draw(layer)
	lines = spec["t"].split("\n")
	x, y = spec.get("x", 110), spec.get("y", H - 120 - len(lines) * int(size * 1.18))
	al = int(255 * a)
	if spec.get("shade", True):
		im = shade(im, a, y)
	if spec.get("label"):
		# Le nom de la station, sur sa petite plaque, comme sur l'autoradio du jeu.
		lf = font(30)
		w = d.textlength(spec["label"], font=lf)
		c = tuple(int(spec.get("color", "#e08a4a")[j:j + 2], 16) for j in (1, 3, 5))
		d.rounded_rectangle((x, y - 62, x + w + 40, y - 14), 24, fill=c + (al,))
		d.text((x + 20, y - 57), spec["label"], font=lf, fill=(36, 20, 44, al))
	for k, line in enumerate(lines):
		xx = x if x != "c" else (W - d.textlength(line, font=f)) / 2
		yy = y + k * int(size * 1.18)
		d.text((xx, yy + 3), line, font=f, fill=(30, 18, 40, int(al * 0.55)))
		d.text((xx, yy), line, font=f, fill=CREAM + (al,))
	return Image.alpha_composite(im.convert("RGBA"), layer).convert("RGB")


_ramp = {}


def shade(im, a, y):
	"""Le bas de l'image s'assombrit un peu sous le texte : on lit sans contour ni cadre."""
	if y not in _ramp:
		g = np.clip((np.arange(H) - (y - 190)) / 300.0, 0, 1) ** 1.3 * 0.5
		_ramp[y] = np.repeat(g[:, None], W, 1)
	x = np.asarray(im, np.float32)
	k = (1.0 - _ramp[y] * a)[..., None]
	return Image.fromarray((x * k + np.array([24, 14, 34], np.float32) * (1 - k)).clip(0, 255).astype(np.uint8))


_sign = [Image.open(os.path.join(HERE, "sign_%s.png" % k)).convert("RGBA") for k in ("bandeau", "store")]  # lues avant les fils
BAR = 192  # bas du bandeau dans l'image de l'enseigne : le store se déroule à partir de là


def lay_sign(im, i, y=300):
	"""L'enseigne : le bandeau se pose, puis le store se déroule et rebondit un peu."""
	band, store = _sign
	if i < 0:
		return im
	im = im.convert("RGBA")
	x = (W - band.width) // 2
	drop = int(-46 * (1.0 - ease(i / 5.0)))
	t = (i - 5) / FPS
	k = 0.0 if t <= 0 else 1.0 - math.exp(-9.0 * t) * math.cos(17.0 * t)
	if k > 0.02:
		h = max(2, int((store.height - BAR) * k))
		part = store.crop((0, BAR, store.width, store.height)).resize((store.width, h), Image.BICUBIC)
		im.alpha_composite(part, (x, y + BAR + drop))
	b = band.copy()
	if i < 3:
		b.putalpha(b.getchannel("A").point(lambda v: int(v * (i + 1) / 4)))
	im.alpha_composite(b, (x, y + drop))
	return im.convert("RGB")


# ————————————————————————— Image —————————————————————————

def frame(clip, i):
	n = clip["n"]
	if clip.get("black"):
		im = Image.new("RGB", (W, H), tuple(clip.get("color", (18, 12, 26))))
	else:
		k = clip["from"] + int(i * clip.get("speed", 1.0))
		im = Image.open("%s/%04d.jpg" % (clip["take"], k)).convert("RGB")
		z0, z1 = clip.get("zoom", [1.0, 1.0])
		z = z0 + (z1 - z0) * i / max(1, n - 1)
		if z > 1.001:
			px, py = clip.get("pan", [0.5, 0.5])
			w, h = W / z, H / z
			x, y = (W - w) * px, (H - h) * py
			im = im.resize((W, H), Image.LANCZOS, box=(x, y, x + w, y + h))
	fi, fo = clip.get("fade_in", 0), clip.get("fade_out", 0)
	k = min(1.0, (i + 1) / fi if fi else 1.0, (n - i) / fo if fo else 1.0)
	if k < 1.0:
		im = Image.blend(Image.new("RGB", (W, H), (10, 6, 16)), im, k)
	if "sign" in clip:
		im = lay_sign(im, i - clip["sign"], clip.get("sign_y", 300))
	texts = clip.get("text", [])
	for t in (texts if isinstance(texts, list) else [texts]):
		im = lay_text(im, t if isinstance(t, dict) else {"t": t}, i, n)
	return im


# ————————————————————————— Son —————————————————————————

def sound(cut, total):
	out = np.zeros((int(total * SR / FPS) + SR, 2), np.float32)
	at = 0
	for c in cut["clips"]:
		n = c["n"]
		if not c.get("black") and c.get("speed", 1.0) == 1.0:
			wav, marks = track_of(c["take"])
			if wav:
				x = load_wav_once(wav)
				lead, tail = c.get("lead", 2), c.get("tail", 5)  # le son déborde un peu sur les coupes
				s = int((marks[c["from"]] + cut.get("av_offset", 0) - lead) * SR / FPS)
				e = s + int((n + lead + tail) * SR / FPS)
				seg = x[max(0, s):e].copy() * db(c.get("gain", 0.0))
				fi, fo = int(lead * SR / FPS), int(tail * SR / FPS)
				seg[:fi] *= np.linspace(0, 1, fi)[:, None]
				seg[-fo:] *= np.linspace(1, 0, fo)[:, None]
				p = int((at - lead) * SR / FPS)
				if p < 0:
					seg = seg[-p:]
					p = 0
				out[p:p + len(seg)] += seg
		at += n
	for s in cut.get("sounds", []):
		x = load_wav_once(s["file"]) * db(s.get("gain", 0.0))
		p = int(s["at"] * SR / FPS)
		x = x[: len(out) - p]
		out[p:p + len(x)] += x
	return out


_wavs = {}


def load_wav_once(path):
	if path not in _wavs:
		if not path.endswith(".wav"):
			tmp = "/tmp/_%d.wav" % abs(hash(path))
			subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", path, "-ar", str(SR), "-ac", "2", tmp], check=True)
			_wavs[path] = load_wav(tmp)
		else:
			_wavs[path] = load_wav(path)
	return _wavs[path]


def envelope(points, n):
	"""Volume de la musique dans le temps : [[image, dB], …]."""
	xs = [p[0] * SR / FPS for p in points]
	return db(np.interp(np.arange(n), xs, [p[1] for p in points])).astype(np.float32)[:, None]


def mix(cut, total):
	fx = sound(cut, total)
	fx = sosfilt(butter(2, 45, "hp", fs=SR, output="sos"), fx, axis=0).astype(np.float32)
	n = int(total * SR / FPS)
	fx = fx[:n]
	out = fx * db(cut.get("fx_gain", 0.0))
	for m in ([cut["music"]] if isinstance(cut.get("music"), dict) else cut.get("music", [])):
		x = load_wav_once(m["file"])[int(m.get("start", 0.0) * SR):]
		p = int(m.get("at", 0) * SR / FPS)
		x = x[: n - p]
		y = np.zeros((n, 2), np.float32)
		y[p:p + len(x)] = x
		y *= envelope(m.get("level", [[0, -6]]), n)
		if m.get("duck", 0.0):
			# La musique s'écarte un peu quand le jeu fait du bruit.
			e = np.abs(fx).max(1)
			w = SR // 20
			e = np.convolve(e, np.ones(w) / w, "same")
			y *= db(-m["duck"] * np.clip(e / 0.12, 0, 1))[:, None]
		out += y
	return out


def build(path, dest):
	cut = json.load(open(path))
	base = cut.get("takes", "")
	for c in cut["clips"]:
		if "take" in c and not c["take"].startswith("/"):
			c["take"] = os.path.join(base, c["take"])
	if cut.get("beat"):
		pos, beats = 0, 0.0
		for c in cut["clips"]:
			if "b" in c:
				beats += c["b"]
				c["n"] = round(beats * cut["beat"]) - pos
			else:
				beats += c["n"] / cut["beat"]
			pos += c["n"]
	total = sum(c["n"] for c in cut["clips"])
	x = mix(cut, total)
	peak = np.abs(x).max()
	wav = dest + ".wav"
	wavfile.write(wav, SR, (x / max(1.0, peak) * 0.95 * 32767).astype(np.int16))
	low = os.environ.get("DRAFT")
	enc = ["-preset", "veryfast", "-crf", "24", "-s", "960x540"] if low else ["-preset", "slow", "-crf", "14", "-maxrate", "40M", "-bufsize", "60M"]
	ff = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % (W, H), "-r", str(FPS), "-i", "-",
		"-i", wav, "-vf", "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p" , "-c:v", "libx264", *enc, "-profile:v", "high", "-g", "60",
		"-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
		"-af", "loudnorm=I=-15:TP=-1.2:LRA=11,aresample=48000", "-c:a", "aac", "-b:a", "320k", "-movflags", "+faststart", dest], stdin=subprocess.PIPE)
	from concurrent.futures import ThreadPoolExecutor
	jobs = [(c, i) for c in cut["clips"] for i in range(c["n"])]
	with ThreadPoolExecutor(4) as pool:
		for k in range(0, len(jobs), 32):
			for im in pool.map(lambda j: frame(*j).tobytes(), jobs[k:k + 32]):
				ff.stdin.write(im)
	ff.stdin.close()
	ff.wait()
	os.remove(wav)
	print(dest, "%.1f s" % (total / FPS))


if __name__ == "__main__":
	build(sys.argv[1], sys.argv[2])
