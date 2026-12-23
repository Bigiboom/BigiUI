# Usage : python -B outils/formes.py. Formes des autres thèmes : gélule (Brume), biseau (Braise), angles droits (Encre, Légende).
# Mêmes proportions et mêmes tailles que les lamelles d'outils/images.py : l'addon change seulement de préfixe.
import pathlib, math
from PIL import Image, ImageDraw
D = pathlib.Path(__file__).resolve().parents[1] / "addon/BIGILUA/Images"
K = 8
def sauve(nom, m):
    im = Image.new("RGBA", m.size, (255, 255, 255, 0)); im.putalpha(m); im.save(D / (nom + ".tga"))
def toile(l, h): m = Image.new("L", (l * K, h * K)); return m, ImageDraw.Draw(m)
# Gélule : le rayon vaut la moitié de la hauteur, plafonné pour rester lisible sur les formes hautes.
def gelule(l, h, q):
    m, d = toile(l, h); W, H = l * K, h * K
    rh = .5 if q >= 1.6 else .22 * max(q, .5) / .9; ry = H * min(.5, rh); rx = min(W * .5, ry * (W / H) / q)
    d.rectangle((rx, 0, W - rx, H), fill=255); d.rectangle((0, ry, W, H - ry), fill=255)
    for x in (0, W - 2 * rx):
        for y in (0, H - 2 * ry): d.ellipse((x, y, x + 2 * rx - 1, y + 2 * ry - 1), fill=255)
    return m.resize((l, h), Image.LANCZOS)
# Biseau : deux coins coupés, haut gauche et bas droit.
def biseau(l, h, q):
    m, d = toile(l, h); W, H = l * K - 1, h * K - 1; c = .3 if q >= 1.2 else .3 * q; y = c * H; x = min(W * .4, c / q * W)
    d.polygon([(x, 0), (W, 0), (W, H - y), (W - x, H), (0, H), (0, y)], fill=255)
    return m.resize((l, h), Image.LANCZOS)
q, i = .5, 1
while q < 80:
    l, h = (64, 64) if q < 1.6 else (128, 64) if q < 3.4 else (256, 64) if q < 8 else (512, 32)
    sauve("gelule%d" % i, gelule(l, h, q)); m = biseau(l, h, q); sauve("biseau%d" % i, m); sauve("biseaui%d" % i, m.transpose(Image.FLIP_LEFT_RIGHT)); q *= 1.22; i += 1
# Panneaux étirés en neuf morceaux.
def rond(n, r, bord=0):
    m, d = toile(n, n); d.rounded_rectangle((0, 0, n * K - 1, n * K - 1), r * K, fill=255)
    if bord: d.rounded_rectangle((bord * K, bord * K, (n - bord) * K - 1, (n - bord) * K - 1), max(0, r - bord) * K, fill=0)
    return m.resize((n, n), Image.LANCZOS)
for r, n in ((3, 16), (6, 16), (8, 32), (14, 32)):
    sauve("rcoin%d" % r, rond(n, r)); sauve("rbord%d" % r, rond(n, r, 1.5)); sauve("dcoin%d" % r, rond(n, 0)); sauve("dbord%d" % r, rond(n, 0, 1.5))
sauve("rmasque", rond(64, 13)); sauve("dmasque", rond(64, 0)); sauve("rpage", rond(256, 14)); sauve("dpage", rond(256, 0))
print(i - 1, "proportions")
