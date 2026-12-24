# Usage : python outils/esprit.py. Dessine les ailes de l'esprit guide (Images/esprit.tga) : trois filets de lumière enroulés autour d'un cœur vide.
import pathlib
import numpy as np
from PIL import Image
D = pathlib.Path(__file__).resolve().parents[1] / "addon/BIGILUA/Images"
N, K = 128, 4
y, x = np.mgrid[0:N * K, 0:N * K] / (N * K - 1) * 2 - 1
r, a = np.hypot(x, y), np.arctan2(y, x)
t = np.zeros_like(r)
for k, (long, fin) in enumerate(((1, .15), (.84, .11), (.7, .13))):
    # Chaque filet s'éloigne en tournant, s'affine et s'éteint au bout.
    tourne = a - k * 2.094 - 2.7 * r ** .8
    ecart = np.abs((tourne + np.pi) % (2 * np.pi) - np.pi) * np.maximum(r, .04)
    large = fin * (1 - .72 * np.clip(r / long, 0, 1))
    t = np.maximum(t, np.exp(-(ecart / large) ** 2) * np.clip(1 - r / long, 0, 1) ** .9 * np.clip(r / .16, 0, 1))
t = t + .30 * np.exp(-(r / .30) ** 2)
t = np.clip(t, 0, 1) * np.clip((1 - r) / .12, 0, 1)
t = t.reshape(N, K, N, K).mean((1, 3))
im = np.full((N, N, 4), 255, "uint8"); im[..., 3] = (t * 255).round()
Image.fromarray(im).save(D / "esprit.tga")
