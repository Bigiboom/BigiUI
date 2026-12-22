# Usage : python -B outils/procs.py. Peint les ailes des alertes de proc, une par élément (addon/BIGILUA/Procs/).
# aile_<élément>.tga : le corps net, 256x512, aile gauche. aile_<élément>f.tga : 16 images d'énergie en boucle, 4x4 cases de 128x256.
import pathlib, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
D = pathlib.Path(__file__).resolve().parents[1] / "addon/BIGILUA/Procs"
L, H, K = 256, 512, 2
CX, CY, R = 348., 256., 226.
# Rampes : sombre, teinte, clair, blanc.
RAMPES = {
    "givre": [(4, 22, 60), (28, 120, 214), (120, 214, 255), (240, 253, 255)],
    "feu": [(70, 6, 0), (226, 58, 4), (255, 164, 34), (255, 246, 196)],
    "arcane": [(28, 6, 74), (128, 52, 232), (212, 142, 255), (253, 240, 255)],
    "sacre": [(74, 38, 2), (226, 146, 22), (255, 216, 106), (255, 252, 228)],
    "nature": [(4, 40, 14), (34, 150, 50), (150, 240, 96), (244, 255, 214)],
    "ombre": [(18, 4, 46), (88, 30, 182), (176, 104, 255), (244, 224, 255)],
    "acier": [(54, 2, 4), (206, 26, 20), (255, 128, 84), (255, 240, 226)],
}
def lisse(a, b, x): x = np.clip((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)
def rampe(nom, v):
    c = np.array(RAMPES[nom], float); v = np.clip(v, 0, 1)
    return np.stack([np.interp(v, (0, .38, .72, 1), c[:, i]) for i in range(3)], -1)
def arc(a, r=R): a = np.radians(a); return CX - r * np.cos(a), CY + r * np.sin(a)
def flou(a, r):
    n = int(r * 2.6) + 1; k = np.exp(-(np.arange(-n, n + 1) / r) ** 2 / 2); k /= k.sum()
    for axe in (0, 1): a = np.apply_along_axis(lambda x: np.convolve(np.pad(x, n), k, "valid"), axe, a)
    return a

class Toile:
    def __init__(s, nom):
        s.nom, s.c, s.a, s.vif = nom, np.zeros((H * K, L * K, 3)), np.zeros((H * K, L * K)), np.zeros((H * K, L * K))
    # Une forme : repère local (s le long de 0 à 1, t en travers en pixels). « f » rend (couverture, valeur, brillance).
    def pose(s, x, y, angle, long, f, courbe=0.):
        m = long * 1.15 + 24
        x0, x1 = int(max(0, (x - m) * K)), int(min(L * K, (x + m) * K)); y0, y1 = int(max(0, (y - m) * K)), int(min(H * K, (y + m) * K))
        if x0 >= x1 or y0 >= y1: return
        yy, xx = np.mgrid[y0:y1, x0:x1]; px, py = (xx + .5) / K - x, (yy + .5) / K - y
        a = np.radians(angle); u, t = px * np.cos(a) + py * np.sin(a), -px * np.sin(a) + py * np.cos(a)
        q = u / long; t = t - courbe * long * np.clip(q, 0, 1) ** 2
        cov, val, bri = f(q, t); cov = np.clip(cov, 0, 1) * (q > 0) * (q < 1)
        z = np.s_[y0:y1, x0:x1]
        s.c[z] = s.c[z] * (1 - cov[..., None]) + rampe(s.nom, val) * cov[..., None]
        s.a[z] = 1 - (1 - s.a[z]) * (1 - cov)
        s.vif[z] = np.maximum(s.vif[z] * (1 - cov * .6), cov * bri)
    def fini(s, halo=.62):
        # Halo coloré sous les formes, éclat blanc par-dessus.
        g = np.clip(flou(s.a, 15 * K) * 1.1, 0, 1) * halo + flou(s.vif, 5 * K) * .55
        eclat = np.clip(flou(s.vif, 1.6 * K) * .9 + flou(s.vif, 6 * K) * .7, 0, 1)
        a = 1 - (1 - s.a) * (1 - np.clip(g, 0, .9))
        c = (s.c * s.a[..., None] + rampe(s.nom, .3 + g * .35) * (np.clip(g, 0, .9) * (1 - s.a))[..., None]) / np.maximum(a, 1e-4)[..., None]
        c = 255 - (255 - c) * (1 - rampe(s.nom, .62 + eclat * .38) / 255 * eclat[..., None])
        a = a * bords()
        im = Image.fromarray(np.dstack([np.clip(c, 0, 255), a * 255]).round().astype("uint8"), "RGBA")
        im.resize((L, H), Image.LANCZOS).save(D / ("aile_" + s.nom + ".tga"), compression="tga_rle")
def bords():
    y, x = np.mgrid[0:H * K, 0:L * K] / K
    return lisse(0, 14, x) * lisse(0, 14, L - x) * lisse(0, 18, y) * lisse(0, 18, H - y)

def cristal(l, rng):
    k = rng.uniform(-.25, .25); e = rng.uniform(.55, .72)
    def f(q, t):
        w = l * np.minimum(.55 + .45 * q / e, 1) * np.minimum(1, (1 - q) / (1 - e)); n = t / np.maximum(w, .3)
        cov = np.clip((w - np.abs(t)) * K + .5, 0, 1)
        val = np.where(n < k, .66 + .16 * q, .3 + .22 * q) + .16 * (np.abs(n) > .8) + .1 * np.sin(q * 23 + n * 5) * (n < k)
        ar = np.exp(-((n - k) * w / .8) ** 2)
        return cov * lisse(0, .12, q), val + ar * .4, ar * (.25 + q * .5) + lisse(.86, 1, q) * .8
    return f
def plume(l, rng):
    ph = rng.uniform(0, 6)
    def f(q, t):
        w = l * np.sin(np.pi * np.clip(q, 0, 1) ** .62) ** .7 * (1 - .25 * q); n = t / np.maximum(w, .3)
        barbe = .5 + .5 * np.sin((q * 1.0 - np.abs(n) * .13) * 150 + ph)
        fente = 1 - .75 * (np.sin((q - np.abs(n) * .13) * 21 + ph) > .955) * (np.abs(n) > .25)
        cov = np.clip((w - np.abs(t)) * K + .5, 0, 1) * fente
        ra = np.exp(-(t / 1.1) ** 2)
        return cov * (.95 - .25 * np.abs(n)), .4 + .34 * q + .12 * barbe - .16 * (n > 0) + ra * .4, ra * .4 + lisse(.8, 1, q) * .45
    return f
def feuille(l, rng):
    def f(q, t):
        w = l * np.sin(np.pi * np.clip(q, 0, 1) ** .8) ** .9; n = t / np.maximum(w, .3)
        ner = np.exp(-(t / .9) ** 2) + .55 * (np.abs(np.sin((q - np.abs(n) * .16) * 26)) < .16) * (np.abs(n) < .92)
        return np.clip((w - np.abs(t)) * K + .5, 0, 1), np.where(n < 0, .62, .36) + .16 * q + ner * .28, np.exp(-(t / 1.) ** 2) * .4 + (np.abs(n) > .86) * .22
    return f
def langue(l, rng, clair=1., doux=2.2):
    ph = rng.uniform(0, 6)
    def f(q, t):
        t = t + np.sin(q * 6 + ph) * l * .38 * q; w = l * (1 - np.clip(q, 0, 1)) ** .85 * np.minimum(1, .5 + q * 4); n = np.abs(t) / np.maximum(w, .3)
        return np.clip((w - np.abs(t)) / doux, 0, 1) * lisse(0, .1, q) * (.95 - .3 * q * (doux > 3)), (.96 - .62 * n ** 1.3 - .3 * q) * clair, np.clip(1 - n * 2, 0, 1) * (1 - q) * .7 * clair
    return f
def entaille(l, rng):
    def f(q, t):
        w = l * np.sin(np.pi * np.clip(q, 0, 1)) ** 1.5; n = t / np.maximum(w, .2)
        fil = np.exp(-((n + .55) * w / 1.1) ** 2)
        return np.clip((w - np.abs(t)) * K + .5, 0, 1), .3 + .5 * lisse(.9, -1, n) + fil * .4 + .06 * np.sin(q * 90 + n * 9), fil * .9 * np.sin(np.pi * np.clip(q, 0, 1))
    return f
def losange(l):
    def f(q, t):
        d = np.abs(q - .5) * 2 + np.abs(t) / l; cad = np.exp(-((d - .84) * l / 1.3) ** 2)
        return np.clip((1 - d) * l * K, 0, 1), .22 + cad * .7 + np.exp(-(d / .3) ** 2) * .7, cad * .5 + np.exp(-(d / .25) ** 2)
    return f

def corps(nom):
    rng = np.random.default_rng(11); t = Toile(nom)
    poids = lambda a: np.cos(np.radians(a * 1.32)) ** 1.15
    if nom == "givre":
        for rang, (n, lo, la, dr) in enumerate(((17, 118, 10, 6), (22, 78, 8, 0), (26, 42, 6, -7))):
            for a in rng.permutation(np.linspace(-59, 59, n)):
                a += rng.uniform(-2, 2); x, y = arc(a, R + dr)
                t.pose(x, y, 180 - a * -1 * -1 + rng.uniform(-15, 15) - a * .25, lo * (.16 + .92 * poids(a)) * rng.uniform(.66, 1.12), cristal(la * rng.uniform(.7, 1.2), rng))
    elif nom == "sacre":
        for n, lo, la, dr in ((15, 128, 12, 0), (17, 92, 11, -6), (20, 56, 9, -10)):
            for a in np.linspace(60, -58, n):
                x, y = arc(a, R + dr); t.pose(x, y, 180 - a + 34 + a * .22, lo * (.22 + .82 * poids(a)) * rng.uniform(.94, 1.05), plume(la * (.55 + .5 * poids(a)), rng), -.2)
    elif nom == "nature":
        for k in range(150):
            a = -64 + 128 * k / 149; x, y = arc(a, R + 7 * np.sin(k * .13)); t.pose(x, y, 90 - a, 7, langue(4.5 * poids(a) + 1.4, rng, .72))
        for n, lo, la in ((17, 92, 15), (21, 58, 11)):
            for i, a in enumerate(np.linspace(58, -58, n)):
                x, y = arc(a, R + rng.uniform(-3, 5)); t.pose(x, y, 180 - a + rng.uniform(18, 52), lo * (.22 + .86 * poids(a)) * rng.uniform(.75, 1.1), feuille(la * (.5 + .55 * poids(a)), rng), -.16)
        for a in np.linspace(48, -50, 9): x, y = arc(a, R - 6); t.pose(x, y, -a - 40, 26 * rng.uniform(.8, 1.2), feuille(6, rng), .2)
    elif nom in ("feu", "ombre"):
        o = nom == "ombre"
        for n, lo, la, cl in ((13, 122, 17, .62), (17, 88, 13, .8), (22, 52, 9, 1.)) if o else ((12, 168, 25, .6), (13, 128, 20, .82), (15, 84, 15, 1.)):
            for a in rng.permutation(np.linspace(60, -56, n)):
                x, y = arc(a, R - 4 + rng.uniform(-5, 5)); t.pose(x, y, 180 - a + (rng.uniform(56, 84) if not o else rng.uniform(-30, 44)), lo * (.2 + .88 * poids(a)) * rng.uniform(.7, 1.15), langue(la * (.55 + .5 * poids(a)), rng, cl * (.8 if o else 1), 2.2 if o else 6.5), (-.28 if not o else rng.choice((-.42, .42))))
    elif nom == "acier":
        for r, l, a0, n in ((R + 58, 7, 0, 330), (R + 30, 13, 4, 380), (R + 2, 8, -5, 330)):
            m = 2 * r * np.sin(np.radians(n / r * 180 / np.pi / 2)) if n / r < 3 else n
            x, y = arc(a0 + np.degrees(m / 2 / r), r)
            # Croissant : corde droite de haut en bas, courbée sur le cercle.
            def f(q, t_, r=r, m=m, g=entaille(l, rng)): return g(q, t_ + (np.sqrt(np.maximum(r * r - ((q - .5) * m) ** 2, 1)) - np.sqrt(r * r - m * m / 4)))
            t.pose(x, y, -90 + a0 * 0, m, f)
        for i in range(46):
            a = rng.uniform(-56, 56); x, y = arc(a, R + rng.uniform(-8, 78)); t.pose(x, y, -90 - a + rng.uniform(-14, 14), rng.uniform(12, 46), entaille(rng.uniform(.8, 2.2), rng))
    elif nom == "arcane":
        yy, xx = np.mgrid[0:H * K, 0:L * K] / K; d = np.hypot(xx - CX, yy - CY); an = np.degrees(np.arctan2(yy - CY, CX - xx))
        z = lambda r, e, m=1: np.exp(-((d - r) / e) ** 2) * m * lisse(62, 50, np.abs(an))
        gr = (np.abs((an + 1.5) % 3 - 1.5) * d * .01745 < .8) * (np.abs(d - R - 24) < 6) * lisse(60, 50, np.abs(an))
        gg = (np.abs((an + 7.5) % 15 - 7.5) * d * .01745 < 1.2) * (np.abs(d - R - 30) < 14) * lisse(60, 50, np.abs(an))
        v = np.clip(z(R, 2.2) + z(R + 14, .9) * .8 + z(R + 48, 1.5) + gr * .7 + gg, 0, 1)
        voile = np.clip(z(R + 30, 24, .5), 0, 1)
        t.a = np.clip(v + voile * .7, 0, 1); t.c = rampe(nom, v * .7 + voile * .5); t.vif = v * .55
        for a, l in ((0, 30), (-30, 19), (30, 19), (-52, 12), (52, 12), (-15, 9), (15, 9)):
            x, y = arc(a, R + 31); t.pose(x + l * np.cos(np.radians(a)), y - l * np.sin(np.radians(a)), 180 - a, l * 2, losange(l * .56))
        for a in np.linspace(-46, 46, 9): x, y = arc(a, R + 62 + 9 * np.cos(np.radians(a * 4))); t.pose(x, y, 180 - a, 24 + 26 * poids(a), entaille(2.6, rng))
    for i in range(30):
        # Poussières détachées.
        a = rng.uniform(-58, 58); x, y = arc(a, R + rng.uniform(20, 124)); r = rng.uniform(1.2, 3.4)
        t.pose(x + r, y, 180, r * 2, lambda q, t_, r=r: (np.clip((r - np.hypot((q - .5) * 2 * r, t_)) * K, 0, 1), .85 + q * 0, .8 + q * 0))
    t.fini()

# Bruit périodique : sa boucle est exacte, dans l'espace comme dans le temps.
def bruit(rng, n, m):
    g = rng.random((n, m))
    def f(v, u):
        v, u = v * n, u * m; i, j = np.floor(v).astype(int), np.floor(u).astype(int); a, b = v - i, u - j; a, b = a * a * (3 - 2 * a), b * b * (3 - 2 * b)
        return (g[i % n, j % m] * (1 - b) + g[i % n, (j + 1) % m] * b) * (1 - a) + (g[(i + 1) % n, j % m] * (1 - b) + g[(i + 1) % n, (j + 1) % m] * b) * a
    return f
def energie(nom):
    rng = np.random.default_rng(5); k = 2; l, h = 128, 256
    y, x = (np.mgrid[0:h * k, 0:l * k] + .5) / k * 2
    d = np.hypot(x - CX, y - CY); u, v = (d - R) / 128, np.arctan2(y - CY, CX - x) / np.radians(128) + .5
    b1, b2, b3, b4 = bruit(rng, 5, 3), bruit(rng, 10, 5), bruit(rng, 20, 8), bruit(rng, 6, 4)
    monte = {"feu": 1, "nature": 1, "sacre": 1, "ombre": 1, "givre": 0, "arcane": 1, "acier": 0}[nom]
    bout = lisse(0, .16, v) * lisse(0, .16, 1 - v)
    out = Image.new("RGBA", (l * 4, h * 4))
    for i in range(16):
        t = i / 16; w = v + t * monte
        g = b4(w, u + .3 - t)
        n = .5 * b1(w + g * .12, u * .8 - t) + .32 * b2(w * 1 + g * .1 + t * monte, u - t) + .18 * b3(w + t * monte, u - t * 2)
        if nom == "feu": e = np.clip((n * 1.75 - .28 - np.clip(u, 0, 2) * 1.0) * 1.7, 0, 1) * lisse(-.16, .04, u)
        elif nom in ("arcane", "acier", "givre"):
            # Filaments : crêtes du bruit.
            c = 1 - np.abs(n * 2 - 1); fil = np.clip((c - .86) / .14, 0, 1) ** 2
            e = (fil * .95 + np.clip(n - .42, 0, 1) * .75) * lisse(-.12, .06, u) * lisse(.95, .2, u)
        else: e = (np.clip(n * 1.9 - .72, 0, 1) + .1) * lisse(-.18, .05, u) * lisse(.98, .1, u)
        e = np.clip(e * bout * {"sacre": .42, "nature": .4, "ombre": .75, "feu": .85}.get(nom, .95), 0, 1) * lisse(0, 16, x) * lisse(0, 8, L - x)
        c = np.dstack([rampe(nom, .22 + e * .7), np.clip(e * 1.15, 0, 1) * 255]).round().astype("uint8")
        out.paste(Image.fromarray(c, "RGBA").resize((l, h), Image.LANCZOS), (i % 4 * l, i // 4 * h))
    out.save(D / ("aile_" + nom + "f.tga"), compression="tga_rle")
def fil():
    # Trait de temps restant : suit le bord intérieur, se vide de haut en bas.
    y, x = (np.mgrid[0:H * K, 0:L * K] + .5) / K; d = np.hypot(x - CX, y - CY); an = np.abs(np.degrees(np.arctan2(y - CY, CX - x)))
    a = (np.clip(1.9 - np.abs(d - R + 17), 0, 1) + .35 * np.exp(-((d - R + 17) / 5) ** 2)) * lisse(58, 48, an)
    im = Image.new("RGBA", (L * K, H * K), (255, 255, 255, 0)); im.putalpha(Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8"))); im = im.resize((L, H), Image.LANCZOS)
    im.transpose(Image.ROTATE_270).save(D / "aile_filh.tga")
    # Les deux ailes dans une seule image, avec leur écart : une aile, un vide, une aile.
    t = im.resize((147, 512), Image.LANCZOS); p = Image.new("RGBA", (512, 512), (255, 255, 255, 0)); p.paste(t, (0, 0)); p.paste(t.transpose(Image.FLIP_LEFT_RIGHT), (365, 0)); p.save(D / "aile_fil.tga")
def fondu():
    y, x = np.mgrid[0:128, 0:32]; a = lisse(0, 20, y) * 255
    im = Image.new("RGBA", (32, 128), (255, 255, 255, 0)); im.putalpha(Image.fromarray(a.astype("uint8"))); im.save(D / "aile_fondu.tga")
def fait(x): x[0](*x[1:])
if __name__ == "__main__":
    D.mkdir(exist_ok=True)
    noms = sys.argv[1:] or list(RAMPES)
    with ProcessPoolExecutor(8) as p: list(p.map(fait, [(corps, n) for n in noms] + [(energie, n) for n in noms] + [(fil,), (fondu,)]))
