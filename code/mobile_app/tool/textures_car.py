"""Textures du car réel pour le moteur 3D (flancs, avant, arrière)."""
import sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance
from rect import coeffs

IMG = sys.argv[1]
OUT = sys.argv[2]
os.makedirs(OUT, exist_ok=True)


def load(n):
    return Image.open(os.path.join(IMG, f"{n}.jpg")).convert("RGB")


def blur_box(im, box, r=9):
    reg = im.crop(box).filter(ImageFilter.GaussianBlur(r))
    im.paste(reg, box[:2])


def rectify(im, quad, W, H):
    c = coeffs([(0, 0), (W, 0), (W, H), (0, H)], quad)
    return im.transform((W, H), Image.PERSPECTIVE, c, Image.BICUBIC)


def rounded_mask(W, H, polys_fn, k=4):
    m = Image.new("L", (W * k, H * k), 0)
    d = ImageDraw.Draw(m)
    polys_fn(d, k)
    return m.resize((W, H), Image.LANCZOS)


# ---------------------------------------------------------------- flanc
W, H = 1400, 400
side = rectify(load(7), [(20, 273), (1240, 213), (1240, 643), (12, 598)], W, H)
side = ImageEnhance.Brightness(side).enhance(1.45)
side = ImageEnhance.Contrast(side).enhance(1.08)
side = ImageEnhance.Color(side).enhance(1.1)


def side_shape(d, k):
    # Caisse : de x=4 à x=1394, toit y=2, jupe y=372 (avant) -> 362 (arrière).
    d.rounded_rectangle([4 * k, 2 * k, 1393 * k, 372 * k], radius=26 * k, fill=255)
    d.polygon([(4 * k, 300 * k), (1393 * k, 300 * k), (1393 * k, 363 * k), (4 * k, 373 * k)], fill=255)
    for cx, cy in [(283, 345), (1015, 343)]:
        r = 56
        d.ellipse([(cx - r) * k, (cy - r) * k, (cx + r) * k, (cy + r) * k], fill=255)


mask = rounded_mask(W, H, side_shape)
left = side.copy()
left.putalpha(mask)

# Flanc opposé : miroir, puis texte remis à l'endroit.
a = np.asarray(side).astype(np.float32)
m = a[:, ::-1].copy()
x0, x1, y0, y1 = 330, 1240, 140, 222


def blue_mask(arr):
    r, g, b = arr[..., 0], arr[..., 1], arr[..., 2]
    return np.clip(((b - r) - 8) / 22, 0, 1)


# 1) efface le texte inversé (remplissage par le fond voisin)
reg = m[y0:y1, W - x1:W - x0]
bm = blue_mask(reg)
bm = np.asarray(Image.fromarray((bm * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.5))) / 255.0
w = 1 - bm
num = np.stack([np.asarray(Image.fromarray(np.clip(reg[..., c] * w, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(10)), np.float32) for c in range(3)], -1)
den = np.asarray(Image.fromarray((w * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(10)), np.float32)[..., None] / 255.0
bg = num / np.maximum(den, 0.05)
reg = reg * (1 - bm[..., None]) + bg * bm[..., None]
# 2) colle le texte d'origine (lisible) au même endroit
src = a[y0:y1, x0:x1]
tm = blue_mask(src)
tm = np.asarray(Image.fromarray((tm * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.6))) / 255.0
reg = reg * (1 - tm[..., None]) + src * tm[..., None]
m[y0:y1, W - x1:W - x0] = reg
right = Image.fromarray(np.clip(m, 0, 255).astype(np.uint8))
right.putalpha(mask.transpose(Image.FLIP_LEFT_RIGHT))

left.save(os.path.join(OUT, "flanc_avant_gauche.webp"), quality=88)
right.save(os.path.join(OUT, "flanc_avant_droite.webp"), quality=88)

# ---------------------------------------------------------------- avant
fr = load(11)
blur_box(fr, (378, 966, 550, 1016), 10)
front = rectify(fr, [(95, 6), (845, 6), (882, 1032), (63, 1032)], 600, 776)
front = ImageEnhance.Contrast(front).enhance(1.05)


def front_shape(d, k):
    d.rounded_rectangle([0, 0, 600 * k - 1, 776 * k - 1], radius=40 * k, fill=255)


front.putalpha(rounded_mask(600, 776, front_shape))
front.save(os.path.join(OUT, "avant.webp"), quality=88)

# ---------------------------------------------------------------- arrière
re = load(4)
blur_box(re, (414, 824, 532, 866), 8)
rear = rectify(re, [(198, 172), (714, 172), (740, 896), (176, 896)], 600, 776)
rear = ImageEnhance.Brightness(rear).enhance(1.55)
rear = ImageEnhance.Contrast(rear).enhance(1.1)
rear.putalpha(rounded_mask(600, 776, front_shape))
rear.save(os.path.join(OUT, "arriere.webp"), quality=88)

# Couleur moyenne de la caisse (toit).
body = np.asarray(side)[250:290, 500:900].reshape(-1, 3).mean(0)
print("caisse", [int(v) for v in body])
