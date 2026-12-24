# Usage : python -B outils/papiers.py [page lettre ardoise ecrin cadran tambour]. Fabrique les matières des lieux : page de grimoire, feuille de lettre, ardoise du marchand, écrin de la banque, cadran de l'atelier.
import pathlib
import numpy as np, cv2
D = pathlib.Path(__file__).resolve().parents[1] / "addon/BIGILUA/Images"
r = np.random.default_rng(11)
def nuage(n, k):  # taches douces, de -1 à 1
    m = cv2.resize(r.random((k, k), np.float32), (n, n), interpolation=cv2.INTER_CUBIC); return (m - m.min()) / np.ptp(m) * 2 - 1
def ecrit(nom, rgb, a):
    from PIL import Image
    im = np.dstack([np.clip(rgb, 0, 1), np.clip(a, 0, 1)[..., None]]) * 255; Image.fromarray(im.round().astype(np.uint8), "RGBA").save(D / (nom + ".tga")); print(nom, im.shape)
def lisse(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def fibres(n, nb):
    m = np.zeros((n, n), np.float32)
    for _ in range(nb): x, y, t, l = r.random() * n, r.random() * n, r.random() * 6.28, 6 + r.random() * n / 40; cv2.line(m, (int(x), int(y)), (int(x + np.cos(t) * l), int(y + np.sin(t) * l)), float(r.choice([-1, 1])), 1, cv2.LINE_AA)
    return cv2.GaussianBlur(m, (0, 0), .8)
def papier(n, c): return np.float32(c)[None, None] * (1 + .05 * nuage(n, 5) + .035 * nuage(n, 17) + .05 * fibres(n, n) + r.normal(0, .012, (n, n)))[..., None]
def page(n=1024):
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    p = papier(n, (.80, .725, .61))
    # La reliure creuse la page à gauche, le bord s'assombrit à droite.
    o = 1 - .30 * np.exp(-x / .042) - .13 * np.exp(-x / .15) + .07 * np.exp(-((x - .2) / .1) ** 2); o *= 1 - .26 * lisse(.62, .97, x) - .16 * lisse(.7, 1, y) - .10 * lisse(.2, 0, y); p *= o[..., None]
    bx, bh, bb = .966 + .0015 * nuage(n, 60)[:, :1], .013, .982
    dedans = (x < bx) & (y > bh) & (y < bb)
    # La tranche : les pages de dessous dépassent d'un rien.
    t = (x < bx + .014) & (y > bh + .003) & (y < bb + .008); s = np.float32((.62, .55, .45))[None, None] * (.62 + .3 * (np.sin(x * n * 1.9) * .5 + .5))[..., None]
    cuir = np.float32((.17, .105, .12))[None, None] * (1 + .25 * nuage(n, 90) + .12 * r.normal(0, 1, (n, n)))[..., None]
    fil = (np.abs(x - .991) < .0013) & (y > .0065) & (y < .9935) | (np.abs(y - .0065) < .0013) & (x < .991) | (np.abs(y - .9935) < .0013) & (x < .991)
    im = np.where(dedans[..., None], p, np.where(t[..., None], s, np.where(fil[..., None], np.float32((.72, .56, .30))[None, None], cuir)))
    a = lisse(0, .003, 1 - x) * lisse(0, .003, y) * lisse(0, .003, 1 - y); ecrit("feuille", im, a)
def lettre(n=1024):
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    p = papier(n, (.84, .775, .68)); o = 1 - .14 * lisse(.6, 1, y) - .1 * lisse(.7, 1, x)
    for q in (.34, .67): o *= 1 - .10 * np.exp(-np.abs(y - q) / .004) + .05 * np.exp(-np.abs(y - q - .008) / .01)  # deux plis
    b = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y)) + .0025 * nuage(n, 70) + .002 * nuage(n, 160); o *= 1 - .3 * np.exp(-b / .008); ecrit("feuillet", p * o[..., None], lisse(.004, .0075, b))
def bois(n, c):  # veines couchées, un peu noueuses
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n; v = y * 95 + .7 * nuage(n, 4) + .25 * nuage(n, 14)
    return np.float32(c)[None, None] * (1 + .16 * np.sin(v * 6.28) + .1 * np.sin(v * 17.1) + .12 * nuage(n, 40) + r.normal(0, .02, (n, n)))[..., None]
def cadre(n, e, ex, bord):
    """Cadre de bois d'épaisseur e, éclairé d'en haut. Rend (couleur, masque du cadre, distance au bord intérieur)."""
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n; g, d, h, b = x / ex, (1 - x) / ex, y, 1 - y; m = np.minimum(np.minimum(g, d), np.minimum(h, b))
    t = bois(n, bord); c = np.where((np.minimum(g, d) < np.minimum(h, b))[..., None], t.transpose(1, 0, 2), t); q = np.clip(m / e, 0, 1)
    o = .62 + .6 * np.clip(np.sin(q * np.pi), 0, 1) ** .7 * np.where(m == h, 1.15, np.where(m == b, .75, .92)); return c * o[..., None], lisse(e, e - .002, m), m - e
def ardoise(n=1024):
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n; c, k, q = cadre(n, .026, .84, (.34, .20, .11))
    # Craie mal effacée : longues traînées pâles.
    tr = cv2.GaussianBlur(np.float32(r.random((n, n)) > .985), (0, 0), sigmaX=34, sigmaY=3); tr = tr / tr.max(); M = cv2.getRotationMatrix2D((n / 2, n / 2), 14, 1.4); tr = cv2.warpAffine(tr, M, (n, n))
    s = np.float32((.115, .135, .135))[None, None] * (1 + .10 * nuage(n, 7) + .07 * nuage(n, 60) + r.normal(0, .03, (n, n)))[..., None] + (.05 * tr * (.5 + .5 * nuage(n, 6)))[..., None]
    s *= (1 - .6 * np.exp(-np.clip(q, 0, 1) / .012) - .12 * lisse(.6, 1, y))[..., None]; ecrit("ardoise", s * (1 - k[..., None]) + c * k[..., None], np.ones((n, n)))
def ecrin(n=1024):
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n; c, k, q = cadre(n, .022, .9, (.23, .13, .08))
    # Velours : le poil accroche la lumière par larges plis, capitonné très doucement.
    p = .5 + .5 * np.cos((x * 7 + y * 7) * 6.28) * np.cos((x * 7 - y * 7) * 6.28)
    v = np.float32((.19, .062, .082))[None, None] * (1 + .22 * nuage(n, 6) + .10 * (p - .5) + r.normal(0, .05, (n, n)))[..., None] * (1 + .35 * np.exp(-(((x - .4) / .45) ** 2 + ((y - .25) / .4) ** 2)))[..., None]
    v *= (1 - .68 * np.exp(-np.clip(q, 0, 1) / .016))[..., None]; im = v * (1 - k[..., None]) + c * k[..., None]
    f = np.exp(-((q - .003) / .0016) ** 2); im = im * (1 - f[..., None]) + np.float32((.78, .60, .30))[None, None] * f[..., None]; ecrit("ecrin", im, np.ones((n, n)))
def cadran(n=1024):
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n * 2 - 1; d, a = np.hypot(x, y), np.arctan2(y, x)
    b = cv2.warpPolar(r.normal(0, 1, (n, n)).astype(np.float32), (n, n), (n / 2, n / 2), n / 2, cv2.INTER_LINEAR | cv2.WARP_INVERSE_MAP | cv2.WARP_POLAR_LINEAR); b = cv2.GaussianBlur(b, (0, 0), .8)
    m = np.float32((.22, .185, .165))[None, None] * (1 + .10 * b + .30 * np.cos(2 * a + 1.1) * lisse(.1, .5, d) + .12 * nuage(n, 6))[..., None]
    def gorge(q, l, p): return -p * np.exp(-((d - q) / l) ** 2) + p * .8 * np.exp(-((d - q - l * 1.6) / l) ** 2) * (.5 - .5 * np.sin(a))
    o = 1 + gorge(.80, .022, .62) + gorge(.965, .008, .7) + gorge(.60, .005, .6) + gorge(.40, .006, .6)
    # Graduations : douze grandes, soixante petites, frappées dans le métal.
    for nb, d0, d1, l in ((60, .905, .94, .0028), (12, .87, .945, .006), (24, .43, .46, .003)): t = np.abs(((a / 6.2832 * nb + .5) % 1) - .5) / nb * 6.2832 * d; o -= .62 * np.exp(-(t / l) ** 2) * lisse(d0 - .004, d0, d) * lisse(d1 + .004, d1, d)
    o *= 1 - .45 * lisse(.35, 0, d); o += .35 * np.exp(-((d - .985) / .006) ** 2) * (.5 - .5 * np.sin(a)); ecrit("cadran", m * np.clip(o, .1, 2)[..., None], lisse(.996, .990, d) * .94)
def tambour(n=1024):
    """Tambour à broder : un cercle de bois, la toile tendue dedans, un point de croix sur le bord."""
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n * 2 - 1; d, a = np.hypot(x, y), np.arctan2(y, x)
    tr = .5 + .25 * np.sin(x * n * .55) * np.sin(y * n * .55) + .12 * np.sin(x * n * .27 + 3 * nuage(n, 5)); t = np.float32((.50, .43, .36))[None, None] * (.62 + .25 * tr + .10 * nuage(n, 6) - .28 * lisse(.45, .82, d) - .3 * lisse(.42, .0, d))[..., None]
    for nb, q, w, c in ((72, .735, .020, (.62, .20, .20)), (36, .44, .016, (.28, .42, .46))):
        u = (a / 6.2832 * nb) % 1 - .5; h = (d - q) / w; k = np.exp(-((np.abs(np.abs(u * 2) - np.abs(h)) / .22) ** 2)) * (np.abs(h) < 1) * (np.abs(u) < .42); t = t * (1 - k[..., None] * .85) + np.float32(c)[None, None] * k[..., None] * .85
    v = np.float32((.44, .27, .15))[None, None] * (1 + .14 * np.sin(a * 40 + 6 * nuage(n, 5) + d * 90) + .10 * nuage(n, 30))[..., None]; e = np.clip((d - .83) / .15, 0, 1); rel = (.45 + .85 * np.sin(e * np.pi) ** 1) * (1 - .4 * np.sin(a)); rel *= 1 - .7 * np.exp(-((e - .5) / .035) ** 2)
    k = lisse(.828, .834, d)[..., None]; im = t * (1 - .55 * np.exp(-np.clip(.83 - d, 0, 1) / .03))[..., None] * (1 - k) + v * rel[..., None] * k; ecrit("tambour", im * .72, lisse(.985, .978, d) * .97)
if __name__ == "__main__":
    import sys
    for f in sys.argv[1:] or ("page", "lettre", "ardoise", "ecrin", "cadran", "tambour"): globals()[f]()
