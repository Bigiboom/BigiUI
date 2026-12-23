# Images du mode manette : symboles des boutons, croix directionnelle et anneau de visée. python outils/manette.py
import pathlib, math
from PIL import Image, ImageDraw, ImageFilter, ImageChops
D = pathlib.Path(__file__).resolve().parents[1] / "addon/BIGILUA/Images"; N, K = 64, 4
def pose(nom, m, n=N):
    im = Image.new("RGBA", m.size, (255, 255, 255, 0)); im.putalpha(m); im.resize((n, n), Image.LANCZOS).save(D / (nom + ".tga"))
def toile(n=N): m = Image.new("L", (n * K, n * K)); return m, ImageDraw.Draw(m)
def trait(d, p, w):
    q = [(x * K, y * K) for x, y in p]; w *= K; d.line(q, fill=255, width=round(w), joint="curve")
    for x, y in q: d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=255)
# Formes de la manette PlayStation, au trait.
m, d = toile(); trait(d, [(18, 18), (46, 46)], 6); trait(d, [(46, 18), (18, 46)], 6); pose("m_croix", m)
m, d = toile(); d.ellipse((13 * K, 13 * K, 51 * K, 51 * K), outline=255, width=6 * K); pose("m_rond", m)
m, d = toile(); trait(d, [(17, 17), (47, 17), (47, 47), (17, 47), (17, 17)], 6); pose("m_carre", m)
m, d = toile(); trait(d, [(32, 14), (51, 46), (13, 46), (32, 14)], 6); pose("m_triangle", m)
# Croix directionnelle pleine : quatre bras coupés, un creux au centre. Et un bras seul, pour l'éclairer.
def bras(d, a):
    f = [(25, 24), (25, 9), (28, 5), (36, 5), (39, 9), (39, 24), (32, 30.5)]
    c, s = math.cos(a), math.sin(a)
    d.polygon([((32 + (x - 32) * c - (y - 32) * s) * K, (32 + (x - 32) * s + (y - 32) * c) * K) for x, y in f], fill=255)
m, d = toile(); [bras(d, i * math.pi / 2) for i in range(4)]; pose("m_dpad", m)
m, d = toile(); bras(d, 0); pose("m_bras", m)
# Sauter, interagir, stick.
m, d = toile(); trait(d, [(18, 30), (32, 15), (46, 30)], 5.5); trait(d, [(32, 16), (32, 40)], 5.5); trait(d, [(17, 51), (47, 51)], 5.5); pose("m_saut", m)
m, d = toile(); d.ellipse((26 * K, 26 * K, 38 * K, 38 * K), fill=255)
for a in (0, 1, 2, 3): d.arc((10 * K, 10 * K, 54 * K, 54 * K), a * 90 + 18, a * 90 + 72, fill=255, width=5 * K)
pose("m_agir", m)
m, d = toile(); d.ellipse((8 * K, 8 * K, 56 * K, 56 * K), outline=255, width=4 * K); d.ellipse((19 * K, 19 * K, 45 * K, 45 * K), fill=255); pose("m_stick", m)
# Anneau de visée, étiré en neuf parties (marges de 28) : trait net, deux coins coupés, lueur autour.
# Une version par forme de thème : coins coupés, arrondis (r) ou droits (d).
n = 128; a, b = 34, 94
def anneau(nom, dessine):
    m, d = toile(n); dessine(d, 2.4); large, e = toile(n); dessine(e, 6)
    lueur = large.filter(ImageFilter.GaussianBlur(7 * K)).point(lambda v: min(255, int(v * 1.25)))
    pose(nom, ImageChops.lighter(m, lueur.point(lambda v: int(v * .62))), n)
def coupe(d, w, c=8): d.line([(x * K, y * K) for x, y in [(a + c, a), (b, a), (b, b - c), (b - c, b), (a, b), (a, a + c), (a + c, a)]], fill=255, width=round(w * K), joint="curve")
anneau("bord44", coupe)
anneau("rbord44", lambda d, w: d.rounded_rectangle(((a - w / 2) * K, (a - w / 2) * K, (b + w / 2) * K, (b + w / 2) * K), 11 * K, outline=255, width=round(w * K)))
anneau("dbord44", lambda d, w: d.rectangle(((a - w / 2) * K, (a - w / 2) * K, (b + w / 2) * K, (b + w / 2) * K), outline=255, width=round(w * K)))
# Silhouette de manette au trait, pour la page des réglages : contour adouci à partir de cercles et d'un corps.
w, h, k = 1024, 512, 2
def corps(marge):
    m = Image.new("L", (w * k, h * k)); d = ImageDraw.Draw(m); g = marge * k
    d.rounded_rectangle((250 * k + g, 62 * k + g, 774 * k - g, 318 * k - g), 90 * k, fill=255)
    for s in (-1, 1):
        for t in range(41):
            u = t / 40; x, y, r = 512 + s * (192 + 88 * u), 170 + 236 * u ** 1.25, 112 - 50 * u
            d.ellipse(((x - r) * k + g, (y - r) * k + g, (x + r) * k - g, (y + r) * k - g), fill=255)
    m = m.resize((w, h), Image.LANCZOS).filter(ImageFilter.GaussianBlur(11)).point(lambda v: max(0, min(255, (v - 128) * 12 + 128)))
    return m
plein = corps(0); creux = plein.filter(ImageFilter.GaussianBlur(4)).point(lambda v: max(0, min(255, (v - 205) * 14 + 128)))
def garde(nom, m): im = Image.new("RGBA", m.size, (255, 255, 255, 0)); im.putalpha(m); im.resize((512, 256), Image.LANCZOS).save(D / (nom + ".tga"))
garde("m_corps", plein); garde("m_contour", ImageChops.subtract(plein, creux))
