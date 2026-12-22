# Usage : python -B outils/images.py. Fabrique toutes les formes de l'addon (blanches, teintées en jeu).
# Forme signature : la lamelle, coupée à 12 degrés. Tout ce qui s'étire sans découpe existe en plusieurs proportions.
import pathlib, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
D = pathlib.Path(__file__).resolve().parents[1] / "addon/BIGILUA/Images"
PENTE = math.tan(math.radians(12))
rng = np.random.default_rng(7)
def sauve(nom, masque):
    im = Image.new("RGBA", masque.size, (255, 255, 255, 0)); im.putalpha(masque); im.save(D / (nom + ".tga"))
def champ(nom, a):
    # Un grain d'un demi-niveau casse les paliers des grands dégradés.
    a = np.clip(a, 0, 1) * 255; sauve(nom, Image.fromarray(np.clip(a + rng.uniform(-.5, .5, a.shape) * (a > .6), 0, 255).round().astype("uint8")))
def grille(l, h): y, x = np.mgrid[0:h, 0:l]; return (x + .5) / l, (y + .5) / h
K = 8
# Panneaux : deux coins coupés (haut gauche, bas droit), étirés en neuf morceaux.
def pan(n, r, bord=0):
    m = Image.new("L", (n * K, n * K)); d = ImageDraw.Draw(m)
    def poly(e, c): a, b, q = e * K, (n - e) * K - 1, (r - e * .41) * K; d.polygon([(a + q, a), (b, a), (b, b - q), (b - q, b), (a, b), (a, a + q)], fill=c)
    poly(0, 255)
    if bord: poly(bord, 0)
    return m.resize((n, n), Image.LANCZOS)
for r, n in ((3, 16), (6, 16), (8, 32), (14, 32)): sauve("coin%d" % r, pan(n, r)); sauve("bord%d" % r, pan(n, r, 1.5))
sauve("masque", pan(64, 11))
# Lamelles.
def lame(l, h, q, bord=0):
    m = Image.new("L", (l * K, h * K)); d = ImageDraw.Draw(m); s = min(.45, PENTE / q); W, H = l * K, h * K
    d.polygon([(s * W, 0), (W - 1, 0), (W - 1 - s * W, H - 1), (0, H - 1)], fill=255)
    if bord: b = bord * K; e = b * 1.05; d.polygon([(s * W + e - b * PENTE, b), (W - 1 - e - b * PENTE * 0, b), (W - 1 - s * W - e + b * PENTE, H - 1 - b), (e, H - 1 - b)], fill=0)
    return m.resize((l, h), Image.LANCZOS)
q, i = .5, 1
while q < 80:
    l, h = (64, 64) if q < 1.6 else (128, 64) if q < 3.4 else (256, 64) if q < 8 else (512, 32); m = lame(l, h, q); sauve("lame%d" % i, m); sauve("lamei%d" % i, m.transpose(Image.FLIP_LEFT_RIGHT)); q *= 1.22; i += 1
print(i - 1, "proportions")
sauve("filet", lame(128, 128, 1.174, 2.6))
# Lumières.
x, y = grille(128, 128); d = np.hypot(x - .5, y - .5) * 2
champ("lueur", np.clip(1 - d, 0, 1) ** 2.2)
x, y = grille(32, 32); d = np.hypot(x - .5, y - .5) * 2
champ("point", np.clip(np.exp(-(d / .22) ** 2) + .35 * np.clip(1 - d, 0, 1) ** 2, 0, 1))
x, y = grille(512, 256); u = x - .5 + (y - .5) * PENTE * .5
champ("rayon", (np.exp(-(u / .012) ** 2) * .8 + np.exp(-(u / .09) ** 2) * .4) * np.sin(np.pi * y) ** 1.5)
x, y = grille(256, 8); champ("trait", np.sin(np.pi * x) ** 1.4)
champ("fuite", (1 - x) ** 1.6)
x, y = grille(64, 8); champ("eclat", x ** 2)
x, y = grille(512, 128); d = np.hypot((x - .5) * 2, (y - .5) * 2)
champ("socle", np.exp(-((d - .86) / .022) ** 2) + .55 * np.exp(-((d - .7) / .012) ** 2) + .42 * np.clip(1 - d, 0, 1) ** 1.1)
x, y = grille(128, 256); u = np.abs(x - .5) * 2 / (.35 + .65 * (1 - y)); champ("cone", np.clip(1 - u, 0, 1) ** 1.3 * y ** 1.7 * .9)
m = Image.new("L", (32 * K, 64 * K)); w = 32 * K; ImageDraw.Draw(m).polygon([(w * .62, 0), (w * .88, 0), (w * .88 - 64 * K * PENTE, 64 * K), (w * .62 - 64 * K * PENTE, 64 * K)], fill=255); sauve("pointe", m.resize((32, 64), Image.LANCZOS))
# Voiles : le monde s'éteint là où l'on lit, et reste visible ailleurs.
x, y = grille(512, 256)
# Le coin de la minicarte reste clair : c'est un repère.
trou = np.clip((np.hypot(x * 1920 - 1790, (y * 1080 - 130)) - 120) / 230, 0, 1); trou = trou * trou * (3 - 2 * trou)
champ("voile", (.84 + .16 * np.clip(np.hypot((x - .5) * 1.5, (y - .5) * 1.3), 0, 1)) * (.06 + .94 * trou))
champ("cote", np.clip(1.12 - x * 1.12, 0, 1) ** .62)
champ("coinbas", np.clip(1.5 * (1 - np.hypot(1 - x, 1 - y)), 0, 1) ** .8)
# Danger : le rouge monte des bords de l'écran, le centre reste net.
champ("danger", 1 - (1 - np.clip(1 - np.minimum(x, 1 - x) * 1920 / 210, 0, 1) ** 2.4) * (1 - np.clip(1 - np.minimum(y, 1 - y) * 1080 / 170, 0, 1) ** 2.4))
# Talents : astres et anneaux.
def anneau(n, r, e):
    m = Image.new("L", (n * K, n * K)); d = ImageDraw.Draw(m); c = n * K / 2; d.ellipse((c - r * K, c - r * K, c + r * K, c + r * K), fill=255); d.ellipse((c - (r - e) * K, c - (r - e) * K, c + (r - e) * K, c + (r - e) * K), fill=0); return m.resize((n, n), Image.LANCZOS)
sauve("orbite", anneau(128, 62, 3)); 
m = np.array(anneau(256, 125, 1.6)).astype(float) / 255; x, y = grille(256, 256); champ("orbitefuite", m * ((np.arctan2(y - .5, x - .5) / (2 * np.pi)) % 1) ** 1.5)
m = Image.new("L", (64, 64)); ImageDraw.Draw(m).rectangle((22, 22, 41, 41), fill=255); sauve("ombre", m.filter(ImageFilter.GaussianBlur(9)))
for v in D.glob("masque[0-9]*.tga"): v.unlink()
