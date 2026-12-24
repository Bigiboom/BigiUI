# Usage : python outils/fumee.py. Dessine les deux bouffées de la traînée de quête (Images/fumee1.tga et fumee2.tga) : bruit doux dans un rond.
import pathlib
import numpy as np
from PIL import Image
D = pathlib.Path(__file__).resolve().parents[1] / "addon/BIGILUA/Images"
N = 128
y, x = np.mgrid[0:N, 0:N] / (N - 1) * 2 - 1
for n in (1, 2):
    h, bruit, poids = np.random.default_rng(40 + n), 0, 0
    for c, p in ((3, 1), (6, .55), (12, .3), (24, .14)):
        g = Image.fromarray((h.random((c, c)) * 255).astype("uint8")).resize((N, N), Image.BICUBIC)
        bruit, poids = bruit + np.asarray(g, float) / 255 * p, poids + p
    bruit = np.clip((bruit / poids - .28) / .5, 0, 1)
    r = np.hypot(x, y) + (bruit - .5) * .38
    rond = np.clip(1 - r, 0, 1); rond = rond * rond * (3 - 2 * rond)
    a = np.clip(rond * (.45 + .75 * bruit), 0, 1); a[np.hypot(x, y) > .98] = 0
    t = np.full((N, N, 4), 255, "uint8"); t[..., 3] = (a * 255).round()
    Image.fromarray(t).save(D / f"fumee{n}.tga")
