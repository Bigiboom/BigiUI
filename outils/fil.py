# Usage : python outils/fil.py. Dessine le profil de la ligne au sol (Images/fil.tga) : plein au centre, doux sur les bords, constant dans la longueur.
import pathlib
import numpy as np
from PIL import Image
D = pathlib.Path(__file__).resolve().parents[1] / "addon/BIGILUA/Images"
y = np.abs((np.arange(64) + .5) / 32 - 1)
a = np.clip((.94 - y) / .5, 0, 1); a = a * a * (3 - 2 * a)
im = np.full((64, 16, 4), 255, "uint8"); im[..., 3] = (a[:, None] * 255).round()
Image.fromarray(im).save(D / "fil.tga")
