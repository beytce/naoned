"""Le titre du jeu en enseigne de boutique : bandeau, lettres, store rayé festonné. → sign_bandeau.png et sign_store.png (transparents)"""
import os
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FONT = os.path.join(HERE, "../../assets/fonts/Fredoka-SemiBold.ttf")
S = 3
W, H = 1240, 470
RED, RED_D, CREAM, CREAM_D = (176, 52, 40), (128, 32, 30), (255, 243, 222), (226, 204, 176)


def grad(size, a, b):
	t = np.linspace(0, 1, size[1])[:, None, None]
	x = np.array(a)[None, None] * (1 - t) + np.array(b)[None, None] * t
	return Image.fromarray(np.repeat(x, size[0], 1).astype(np.uint8)).convert("RGBA")


def paste(im, color, mask):
	im.paste(color, (0, 0), mask)


def save(im, dest):
	"""Avec son ombre portée."""
	a = im.getchannel("A").filter(ImageFilter.GaussianBlur(16 * S))
	shadow = Image.new("RGBA", im.size, (24, 10, 34, 255))
	shadow.putalpha(ImageChops.offset(a, 0, 14 * S).point(lambda v: int(v * 0.5)))
	Image.alpha_composite(shadow, im).resize((W, H), Image.LANCZOS).save(dest)


def main(dest):
	w, h = W * S, H * S
	im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
	x0, x1 = 60 * S, w - 60 * S
	top, bar, awn = 40 * S, 200 * S, 330 * S
	# Store : bandes, bord en festons, un peu plus large en bas qu'en haut.
	n = 17
	flare = 26 * S
	for i in range(n):
		a0, a1 = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
		b0, b1 = x0 - flare + (x1 - x0 + 2 * flare) * i / n, x0 - flare + (x1 - x0 + 2 * flare) * (i + 1) / n
		m = Image.new("L", (w, h), 0)
		d = ImageDraw.Draw(m)
		d.polygon([(a0, bar - 8 * S), (a1, bar - 8 * S), (b1, awn), (b0, awn)], fill=255)
		r = (b1 - b0) / 2
		d.ellipse([b0, awn - r, b1, awn + r], fill=255)
		light, dark = (RED, RED_D) if i % 2 == 0 else (CREAM, CREAM_D)
		stripe = Image.new("RGBA", (w, h))
		stripe.paste(grad((w, int(awn - bar + r + 10 * S)), light, tuple(int(l * 0.35 + k * 0.65) for l, k in zip(light, dark))), (0, bar - 8 * S))
		im.paste(stripe, (0, 0), m)
	# Ombre du bandeau sur le store.
	sh = Image.new("L", (w, h), 0)
	ImageDraw.Draw(sh).rectangle([x0, bar, x1, bar + 16 * S], fill=130)
	sh = ImageChops.multiply(sh.filter(ImageFilter.GaussianBlur(9 * S)), im.getchannel("A"))
	im = Image.composite(Image.new("RGBA", (w, h), (60, 14, 30, 255)), im, sh.point(lambda v: int(v * 0.8)))
	save(im, dest.replace(".png", "_store.png"))
	im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
	# Bandeau.
	m = Image.new("L", (w, h), 0)
	ImageDraw.Draw(m).rounded_rectangle([x0 - 14 * S, top, x1 + 14 * S, bar], 18 * S, fill=255)
	band = Image.new("RGBA", (w, h))
	band.paste(grad((w, bar - top), (190, 60, 45), (158, 42, 36)), (0, top))
	im.paste(band, (0, 0), m)
	d = ImageDraw.Draw(im)
	d.rounded_rectangle([x0 - 14 * S, top, x1 + 14 * S, bar], 18 * S, outline=(214, 96, 74, 255), width=3 * S)
	# Lettres en relief.
	f = ImageFont.truetype(FONT, 128 * S)
	t = "PORT-MIRABELLE"
	tw = sum(d.textlength(c, font=f) for c in t) + 3 * S * (len(t) - 1)
	x = (w - tw) / 2
	y = top - 1 * S
	for off, col in ((7 * S, (104, 22, 26, 255)), (0, CREAM + (255,))):
		xx = x
		for c in t:
			d.text((xx, y + off), c, font=f, fill=col)
			xx += d.textlength(c, font=f) + 3 * S
	save(im, dest.replace(".png", "_bandeau.png"))


main(sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "sign.png"))
