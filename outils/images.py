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
# Le lieu peint s'ouvre au coin de la minicarte.
champ("trou", trou)
# Nappe de brume et spirale de portail.
n = np.zeros((256, 512)); 
for o in range(5): k = 4 * 2 ** o; n += np.asarray(Image.fromarray(rng.random((k // 2 + 2, k + 2)).astype("float32")).resize((512, 256), Image.BICUBIC)) * .5 ** o
n = (n - n.min()) / (n.max() - n.min()); champ("nuee", np.clip(n * 1.5 - .35, 0, 1) * np.clip(1 - np.hypot((x - .5) * 2, (y - .5) * 2), 0, 1) ** 1.2)
u, v = grille(256, 256); d = np.hypot(u - .5, v - .5) * 2; a = np.arctan2(v - .5, u - .5)
champ("spirale", (.5 + .5 * np.sin(a * 3 + np.log(d + .03) * 6)) ** 3 * np.clip(1 - d, 0, 1) ** .7 * np.clip(d * 6, 0, 1))
# Fond d'une fenêtre de message, et ombre douce pour lire sur un lieu.
sauve("page", pan(256, 9))
def doux(v): v = np.clip(np.minimum(v, 1 - v) * 5, 0, 1); return v * v * (3 - 2 * v)
champ("nuit", doux(x) * doux(y))
# Ce qui traverse les lieux : lettre, page, oiseau. Le blanc porte l'ombre, l'addon porte la couleur.
def dessine(nom, l, h, f):
    im = Image.new("RGBA", (l * 4, h * 4), (255, 255, 255, 0)); f(ImageDraw.Draw(im), l * 4, h * 4); im.resize((l, h), Image.LANCZOS).save(D / (nom + ".tga"))
def lettre(d, l, h): d.rectangle((6, 6, l - 6, h - 6), fill=(236, 236, 236, 255)); d.polygon([(6, 6), (l - 6, 6), (l / 2, h * .62)], fill=(255, 255, 255, 255)); d.line([(6, 6), (l / 2, h * .62), (l - 6, 6)], fill=(170, 170, 170, 255), width=6); d.ellipse((l / 2 - 16, h * .62 - 20, l / 2 + 16, h * .62 + 12), fill=(150, 90, 90, 255))
def page(d, l, h):
    d.polygon([(10, 14), (l - 22, 6), (l - 8, h - 12), (20, h - 6)], fill=(244, 244, 244, 255))
    for k in range(5): d.line([(40, 44 + k * 34), (l - 46 - (k % 3) * 22, 38 + k * 34)], fill=(150, 150, 150, 255), width=6)
def oiseau(d, l, h): d.polygon([(0, h * .1), (l * .28, h * .02), (l * .5, h * .62), (l * .72, h * .02), (l, h * .1), (l * .74, h * .3), (l * .55, h * .98), (l * .45, h * .98), (l * .26, h * .3)], fill=(255, 255, 255, 255))
dessine("lettre", 64, 48, lettre); dessine("page", 64, 48, page); dessine("oiseau", 64, 32, oiseau)
# Verrou des talents hors de portée.
def cadenas(d, l, h): d.rounded_rectangle((l * .18, h * .44, l * .82, h * .92), l * .08, fill=(255, 255, 255, 255)); d.arc((l * .28, h * .08, l * .72, h * .72), 180, 360, fill=(255, 255, 255, 255), width=int(l * .1)); d.ellipse((l * .44, h * .58, l * .56, h * .7), fill=(255, 255, 255, 0))
dessine("cadenas", 32, 32, cadenas)
# Sens du tri dans les tableaux.
dessine("fleche", 32, 32, lambda d, l, h: d.polygon([(l * .16, h * .32), (l * .84, h * .32), (l * .5, h * .74)], fill=(255, 255, 255, 255)))
# Danger : le rouge monte des bords de l'écran, le centre reste net.
champ("danger", 1 - (1 - np.clip(1 - np.minimum(x, 1 - x) * 1920 / 210, 0, 1) ** 2.4) * (1 - np.clip(1 - np.minimum(y, 1 - y) * 1080 / 170, 0, 1) ** 2.4))
# Talents : astres et anneaux.
def anneau(n, r, e):
    m = Image.new("L", (n * K, n * K)); d = ImageDraw.Draw(m); c = n * K / 2; d.ellipse((c - r * K, c - r * K, c + r * K, c + r * K), fill=255); d.ellipse((c - (r - e) * K, c - (r - e) * K, c + (r - e) * K, c + (r - e) * K), fill=0); return m.resize((n, n), Image.LANCZOS)
sauve("orbite", anneau(128, 62, 3)); 
m = np.array(anneau(256, 125, 1.6)).astype(float) / 255; x, y = grille(256, 256); champ("orbitefuite", m * ((np.arctan2(y - .5, x - .5) / (2 * np.pi)) % 1) ** 1.5)
m = Image.new("L", (64, 64)); ImageDraw.Draw(m).rectangle((22, 22, 41, 41), fill=255); sauve("ombre", m.filter(ImageFilter.GaussianBlur(9)))
for v in D.glob("masque[0-9]*.tga"): v.unlink()
# Fond compact des textes du jeu : bord doux de 24 pixels, étiré en neuf morceaux.
x, y = grille(72, 72); bord = lambda v: (lambda u: u * u * (3 - 2 * u))(np.clip(np.minimum(v, 1 - v) * 3, 0, 1))
champ("pan24", bord(x) * bord(y))
# Aiguille du guide : une lame fendue, claire à gauche, plus sombre à droite. Elle pointe vers le haut.
def aiguille(d, l, h):
    d.polygon([(l * .5, h * .06), (l * .5, h * .72), (l * .2, h * .92)], fill=(255, 255, 255, 255))
    d.polygon([(l * .5, h * .06), (l * .5, h * .72), (l * .8, h * .92)], fill=(178, 178, 178, 255))
dessine("aiguille", 128, 128, aiguille)
