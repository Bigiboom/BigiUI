# Usage : python -B outils/decors.py [nom ...] [--planche fichier.png]. Peint les décors des écrans : un lieu par scène, une ambiance par spécialisation.
# Tout est calculé ici, rien ne vient du jeu. Image 1024 x 512, étirée en 16:9. Le côté gauche reste calme : c'est là qu'on lit.
import sys, math, pathlib, multiprocessing as mp
import numpy as np, cv2
D = pathlib.Path(__file__).resolve().parents[1] / "addon/BIGILUA/Decors"
S = 2; L, H = 1024 * S, 512 * S; R = 16 / 9
Y, X = np.mgrid[0:H, 0:L].astype(np.float32); X = (X + .5) / L * R; Y = (Y + .5) / H
C = lambda h: np.float32([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]) ** 2.2
def lisse(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def bruit(g, n, gx, gy=None, o=5, p=.5):
    """Nuage : bruit fractal, gx mailles en largeur."""
    gy = gy or max(2, round(gx / R)); r = np.random.default_rng(g); s = np.zeros((H, L), np.float32); a = t = 1.0; t = 0
    for i in range(o):
        m = r.random((gy * 2 ** i + 3, gx * 2 ** i + 3)).astype(np.float32); s += a * cv2.resize(m, (L, H), interpolation=cv2.INTER_CUBIC); t += a; a *= p
    s = (s / t - .5) * 2.2 + .5
    return np.clip(s, 0, 1) if n else s
def ligne(g, n, o=7, p=.52):
    r = np.random.default_rng(g); x = np.linspace(0, 1, L); s = np.zeros(L); a = 1
    for i in range(o): k = n * 2 ** i + 1; s += a * np.interp(x, np.linspace(0, 1, k + 1), r.random(k + 1) - .5); a *= p
    return s.astype(np.float32)
def flou(m, r): return cv2.GaussianBlur(m, (0, 0), r * S)
class T:
    def __init__(s, haut, bas, milieu=None, coupe=.6):
        t = Y[..., None]; s.i = C(haut) * (1 - t) + C(bas) * t if not milieu else np.where(t < coupe, C(haut) + (C(milieu) - C(haut)) * lisse(0, coupe, t), C(milieu) + (C(bas) - C(milieu)) * lisse(coupe, 1, t)); s.i = s.i.astype(np.float32)
    def ajoute(s, m, c, f=1): s.i += m[..., None] * C(c) * f; return s
    def couvre(s, m, c): c = C(c) if isinstance(c, str) else c; s.i = s.i * (1 - m[..., None]) + c * m[..., None]; return s
    def halo(s, x, y, r, c, f=1, ex=1, ey=1, p=2): return s.ajoute(np.exp(-(((X - x) / ex) ** 2 + ((Y - y) / ey) ** 2) ** (p / 2) / r ** p), c, f)
    def disque(s, x, y, r, c, f=1): s.i += (lisse(r + .0025, r - .0025, np.hypot(X - x, Y - y)) * f)[..., None] * C(c); return s
    def etoiles(s, g, n, f=1, bas=.75):
        r = np.random.default_rng(g); m = np.zeros((H, L), np.float32)
        for _ in range(n): x, y = r.random() * L, r.random() ** 1.4 * H * bas; cv2.circle(m, (int(x * 16), int(y * 16)), int((.45 + r.random() ** 6 * 1.7) * S * 16 * .6), float(.25 + r.random() ** 3 * 1.4), -1, cv2.LINE_AA, 4)
        return s.ajoute(m + flou(m, 3) * 1.6, "dfeaff", f)
    def nuages(s, g, gx, gy, c, f=1, bas=.45, haut=.8, y0=0, y1=1, p=.5): return s.ajoute(lisse(bas, haut, bruit(g, 1, gx, gy, 6, p)) * lisse(y0 - .12, y0 + .1, Y) * lisse(y1 + .12, y1 - .1, Y), c, f)
    def rais(s, x, y, c, f=1, g=3, ouvre=9, longueur=1.2, serre=.5):
        """Rayons de lumière partant d'un point."""
        a = np.arctan2(Y - y, X - x); r = np.random.default_rng(g); n = 720; t = np.zeros(n)
        for k in (ouvre, ouvre * 2.7, ouvre * 6): v = r.random(int(k) + 2); t += np.interp(np.linspace(0, len(v) - 1, n), np.arange(len(v)), v)
        t = np.clip(t / 3 - serre + .1, 0, 1) * 2.4; m = np.interp((a + np.pi) / (2 * np.pi) * (n - 1), np.arange(n), t).astype(np.float32); d = np.hypot(X - x, Y - y)
        return s.ajoute(flou(m, 1.5) * np.exp(-d / longueur) * lisse(0, .08, d), c, f)
    def crete(s, g, y, amp, c, n=4, brume=None, h=.2, p=.52, arbres=0, ta=.05):
        """Une ligne de relief : silhouette, puis brume à son pied."""
        l = y + ligne(g, n, 8, p) * amp; r = np.random.default_rng(g + 99)
        if arbres:
            x = 0
            while x < L:
                t = ta * (.5 + r.random()) * H; b = l[min(L - 1, int(x))] * H; w = t * .3
                if r.random() < arbres:
                    k = np.arange(L); d = np.abs(k - x); dent = np.abs(np.sin(np.clip(t - d / w * t, 0, t) / t * 22)) * .06; l = np.minimum(l, np.where(d < w, (b - t * (1 - d / w) * (1 + 0 * dent) + dent * t) / H, 9))
                x += t * (.18 + r.random() * .5)
        m = lisse(-.0016, .0016, Y - l[None]); s.couvre(m, c); s.l = l
        d = cv2.GaussianBlur(np.pad(l, 200 * S, 'edge')[None], (0, 0), 26 * S)[0][200 * S:-200 * S]
        if brume: s.ajoute(m * np.clip((Y - d[None]) / h + .12, 0, 1) ** 1.2 * (.55 + .8 * bruit(g + 5, 1, 5, 6)), *brume)
        return s
    def formes(s, l, c, bord=None, f=1, doux=0):
        """Silhouettes : polygones en coordonnées d'écran (0..1,78 ; 0..1). « bord » : liseré de lumière du côté du vecteur donné."""
        m = np.zeros((H, L), np.float32)
        for p in l: cv2.fillPoly(m, [np.round(np.float32(p) * (L / R, H) * 16).astype(np.int32)], 1.0, cv2.LINE_AA, 4)
        if doux: m = flou(m, doux)
        s.couvre(m, c)
        if bord: dx, dy, cb = bord; s.ajoute(np.clip(m - np.roll(m, (int(dy * S), int(dx * S)), (0, 1)), 0, 1), cb, f)
        s.m = m; return s
    def eclair(s, g, x, y, y1, c, f=1, ep=1.6):
        r = np.random.default_rng(g); m = np.zeros((H, L), np.float32)
        def br(x, y, y1, e, d):
            while y < y1 and e > .3:
                a, b = x + (r.random() - .5) * .05 + d, y + .012 + r.random() * .03; cv2.line(m, (int(x / R * L), int(y * H)), (int(a / R * L), int(b * H)), 1.0, max(1, round(e * S)), cv2.LINE_AA)
                if r.random() < .22 and e > .8: br(a, b, min(y1, b + .1 + r.random() * .2), e * .5, (r.random() - .5) * .05)
                x, y = a, b
        br(x, y, y1, ep, 0); return s.ajoute(m * 2.2 + flou(m, 6) * 2.4 + flou(m, 40) * 3, c, f)
    def braises(s, g, n, c, f=1, y0=0, t=1):
        r = np.random.default_rng(g); m = np.zeros((H, L), np.float32)
        for _ in range(n): x, y = r.random() * L, (y0 + r.random() * (1 - y0)) * H; q = (.5 + r.random() ** 4 * 2.4) * S * t; cv2.ellipse(m, (int(x), int(y)), (max(1, int(q * .6)), max(1, int(q))), r.random() * 50 - 25, 0, 360, float(.3 + r.random()), -1, cv2.LINE_AA)
        return s.ajoute(m + flou(m, 4) * 2, c, f)
    def fini(s, expo=1.0, vig=.55, gauche=.35):
        i = 1 - np.exp(-1.55 * expo * np.clip(s.i, 0, None)); v = 1 - vig * np.clip(((X / R - .55) * 1.15) ** 2 + ((Y - .5) * 1.05) ** 2, 0, 1) * 2; v = np.clip(v, .05, 1) * (1 - gauche * (1 - lisse(.0, .42, X / R)))
        i = np.clip(i * v[..., None], 0, 1) ** (1 / 2.2); i = cv2.resize(i, (L // S, H // S), interpolation=cv2.INTER_AREA)
        return np.clip(i * 255 + np.random.default_rng(1).normal(0, .9, i.shape[:2])[..., None], 0, 255).round().astype(np.uint8)
def regulier(cx, cy, r, n, a=0, ex=1): return [(cx + math.cos(a + k * 2 * math.pi / n) * r * ex, cy + math.sin(a + k * 2 * math.pi / n) * r) for k in range(n)]
def arche(x, y, l, h, n=24, pointe=1.35):
    """Ouverture en ogive, le bas à y."""
    p = [(x - l, y)]; [p.append((x - l * math.cos(t * math.pi / 2) ** .9, y - h * .55 - h * .45 * math.sin(t * math.pi / 2) ** pointe)) for t in np.linspace(0, 1, n)]; return p + [(2 * x - a, b) for a, b in reversed(p)]

# --- Ambiances de spécialisation ---
def feu():
    t = T("12060a", "7a1e08", "3a0c0a", .55); t.nuages(3, 4, 7, "c23a10", .55, y1=.6).halo(1.12, .5, .34, "ff7a1c", 1.1, 1.5, .8); t.nuages(9, 6, 9, "20080a", -1.2, y1=.4)
    x, y = 1.14, .30; m = [(x - .52, .82), (x - .3, .6), (x - .17, .42), (x - .085, y + .02), (x - .03, y + .035), (x + .03, y + .025), (x + .08, y), (x + .19, .45), (x + .33, .61), (x + .6, .82)]
    t.halo(x, y, .16, "ffb04a", 2.6, 1, 1.5).nuages(21, 9, 9, "ff6a1a", .5, .5, .85, 0, .34); t.formes([m], "170609", (-3, 3, "ff7a28"), .5); r = np.random.default_rng(4); c = np.zeros((H, L), np.float32)
    for k in range(6):
        a, b = x + (k - 2.5) * .022, y + .03
        while b < .84: a2, b2 = a + (r.random() - .5) * .035 + (k - 2.5) * .006, b + .018; cv2.line(c, (int(a / R * L), int(b * H)), (int(a2 / R * L), int(b2 * H)), 1., int((1.2 + 2 * r.random()) * S), cv2.LINE_AA); a, b = a2, b2
    t.ajoute(c * 1.6 + flou(c, 5) * 2 + flou(c, 26) * 2.2, "ff6a18", 1.5); t.crete(12, .80, .16, "140507", 6, ("ff5a14", .28), .25); f = 1 - np.abs(bruit(31, 0, 9, 14, 5) - .5) * 9; t.ajoute(np.clip(f, 0, 1) ** 2 * lisse(.8, .95, Y), "ff5a12", 1.6)
    t.crete(13, .93, .10, "0a0305", 5); return t.braises(5, 170, "ff9a3c", 1.5, .1).fini(1.05)
def givre():
    t = T("040b1c", "2b6a8c", "0c2a48", .6).etoiles(4, 420, .8, .6)
    for k, (c, f) in enumerate((("3cf0c0", .85), ("58b4ff", .8), ("9a7cff", .45))):
        l = .2 + .07 * k + ligne(40 + k, 3, 3, .4) * .3; d = Y - l[None]; v = np.interp(X[0], np.linspace(0, R, 90), np.random.default_rng(k).random(90)).astype(np.float32); t.ajoute(np.where(d > 0, np.exp(-d / .02), np.exp(d / .17)) * (.35 + .65 * v[None]) * lisse(.1, .7, X / R), c, f)
    t.crete(7, .58, .42, "1d4a68", 4, ("7fd0f0", .30), .3, .56); g = t.l
    n = bruit(8, 1, 14, 22, 5); t.ajoute(lisse(.5, .72, n) * lisse(0, .02, Y - g[None]) * lisse(.24, .02, Y - g[None]), "cfeeff", .55)
    t.crete(17, .72, .34, "0e2a40", 5, ("6cc4ea", .24), .22, .56); g = t.l; t.ajoute(lisse(.52, .7, bruit(18, 1, 18, 26, 5)) * lisse(0, .015, Y - g[None]) * lisse(.14, .01, Y - g[None]), "b8e6ff", .4)
    r = np.random.default_rng(9); q = []
    for x in (.98, 1.08, 1.2, 1.42, 1.53, 1.66, .2): h = .16 + r.random() * .24; a = (r.random() - .5) * .16; w = .018 + .02 * r.random(); q.append([(x - w, 1), (x + a - w * .7, 1 - h * .75), (x + a * 1.2, 1 - h), (x + a + w * .8, 1 - h * .7), (x + w, 1)])
    t.formes(q, "123c58", (-3, 2, "bdf2ff"), 1.0).crete(19, .93, .07, "071522", 5, ("5ab4e0", .2), .1); return t.braises(6, 150, "e6f8ff", .8, 0, .9).fini(1.0)
def arcane():
    t = T("0a0520", "2a1058", "180a3c", .5).etoiles(6, 600, .9, 1); t.nuages(3, 3, 4, "6a34e8", .55, .35, 1.05).nuages(5, 4, 4, "e04ac0", .28, .45, 1.1).nuages(8, 3, 4, "2a6ce8", .35, .45, 1.05)
    x, y = 1.16, .44; d = np.hypot((X - x), (Y - y)); t.halo(x, y, .22, "b07cff", 1.4)
    for r, e, f in ((.36, .0022, .9), (.335, .001, .6), (.25, .0016, .7), (.15, .0012, .6)): t.ajoute(np.exp(-((d - r) / e) ** 2), "d8b8ff", f).ajoute(np.exp(-((d - r) / .012) ** 2), "9a5cff", f * .5)
    a = np.arctan2(Y - y, X - x); t.ajoute(np.exp(-((d - .3475) / .006) ** 2) * (np.sin(a * 48) > .2) * (np.sin(a * 11 + 1) > -.4), "e6d0ff", .55)
    for n, r, b in ((3, .25, .2), (3, .25, .2 + math.pi / 3)):
        m = np.zeros((H, L), np.float32); p = regulier(x, y, r, n, b); cv2.polylines(m, [np.round(np.float32(p) * (L / R, H) * 16).astype(np.int32)], True, 1., S, cv2.LINE_AA, 4); t.ajoute(m + flou(m, 4) * 2, "c49cff", .5)
    r = np.random.default_rng(5); q, q2 = [], []
    for cx, cy, h in ((.86, .60, .15), (1.44, .34, .12), (1.36, .70, .21), (1.62, .60, .16), (1.0, .82, .13), (.62, .36, .07), (1.58, .18, .07), (1.17, .44, .17)): w = h * .3; k = (r.random() - .5) * h * .4; q += [[(cx, cy - h), (cx - w, cy - h * .35), (cx - w * .8 + k * .3, cy + h * .4), (cx + k, cy + h)]]; q2 += [[(cx, cy - h), (cx + w, cy - h * .3), (cx + w * .75 + k * .3, cy + h * .35), (cx + k, cy + h)]]
    t.formes(q, "8a5cf0", (2, 2, "ffffff"), .9).ajoute(flou(t.m, 22), "8a4cff", .9).formes(q2, "35187a", (-2, 1, "c8a8ff"), .8); return t.braises(7, 130, "e2ccff", 1.0).fini(1.0)
def sacre():
    t = T("3a2a14", "160e08", "2a1c0e", .5); x = 1.12; t.halo(x, .28, .34, "ffd88a", 1.7, .9, 1.2)
    for k in range(6):
        e = 1 - k * .14; l, h = .80 * e, 1.06 * e; c = np.float32(C("160d08") + C("b07c34") * (k / 5) ** 1.6 * .5); m = np.zeros((H, L), np.float32); cv2.fillPoly(m, [np.round(np.float32(arche(x, 1.02 - k * .045, l * .60, h * .92)) * (L / R, H) * 16).astype(np.int32)], 1., cv2.LINE_AA, 4)
        n = 1 - m
        if k == 0: t.i[:] = t.i; masques = []
        masques.append((n, c))
    for n, c in reversed(masques): t.couvre(n, c); b = np.clip(flou(1 - n, 2) - (1 - n), 0, 1) * 2; t.ajoute(b, "ffcf80", 1.1)
    f = [arche(x, .52, .055, .34)] + [arche(x + k * .13, .54, .035, .24) for k in (-1, 1)]; t.formes(f, "fff0c0").ajoute(flou(t.m, 14), "ffd080", 1.6).ajoute(flou(t.m, 60), "ffb850", 2.0)
    t.rais(x, .20, "ffd890", .38, 5, 26, .8, .45); t.ajoute(np.exp(-((X - x) / (.03 + (Y - .55) * .55)) ** 2) * lisse(.6, .8, Y), "ffcf80", .6); return t.braises(8, 130, "ffe6b0", .9, .1, .8).fini(.95)
def ombre():
    t = T("07040f", "1c0a2e", "120722", .5); x, y = 1.15, .40; d = np.hypot(X - x, Y - y); a = np.arctan2(Y - y, X - x); t.nuages(4, 3, 4, "4a1c8a", .7, .4, .9).nuages(5, 6, 6, "0a0414", -1.0, .45, .8)
    n = bruit(6, 0, 7, 7, 5); t.ajoute(np.exp(-np.clip(d - .17, 0, 9) / .055) * (.5 + n), "b46cff", 2.0).ajoute(np.exp(-np.abs(d - .172) / .004), "f0d8ff", 1.5); t.rais(x, y, "8a4ce0", .8, 7, 30, .5, .45); t.couvre(lisse(.172, .166, d), "020104")
    r = np.random.default_rng(3); q = []
    for k in range(15):
        bx = r.random() * R; h = .22 + r.random() * .42; w = .010 + r.random() * .016; s = r.random() * 6; g, dr = [], []
        for u in np.linspace(0, 1, 26): cx = bx + math.sin(u * 4.2 + s) * .07 * u ** .7 + (x - bx) * .3 * u * u; g.append((cx - w * (1 - u) ** .8, 1.02 - h * u)); dr.append((cx + w * (1 - u) ** .8, 1.02 - h * u))
        q.append(g + dr[::-1])
    t.formes(q, "0a0514", (-2, 1, "9a5cf0"), .7).crete(14, .93, .1, "060309", 6, ("6a2cc0", .3), .12); return t.braises(9, 110, "c08cff", .9).fini(1.05)
def nature():
    t = T("0f2a18", "06140c", "1c4a26", .4); t.halo(1.18, .12, .4, "d6ff9a", 1.4, 1.2, 1).nuages(3, 7, 7, "2a6a34", .5, .4, .8)
    r = np.random.default_rng(6)
    for k, (c, n, w, f) in enumerate((("2c5c34", 16, .012, .55), ("17391f", 11, .022, .4), ("081a0e", 6, .042, .22))):
        q = []
        for i in range(n):
            x = (i + r.random()) / n * R; e = w * (.7 + .7 * r.random()); s = (r.random() - .5) * .06
            q.append([(x - e * 1.9, 1.02), (x - e, .86), (x - e * .8 + s, 0), (x + e * .7 + s, 0), (x + e, .85), (x + e * 2.1, 1.02)])
            for j in range(2): yb = .1 + r.random() * .4; sg = 1 if r.random() > .5 else -1; q.append([(x + s * (1 - yb), yb + .02), (x + sg * w * 7, yb - .09), (x + sg * w * 7.2, yb - .1), (x + s * (1 - yb), yb - .01)])
        t.formes(q, c, (-2.5 - k, 1, "c8ff90"), f).nuages(20 + k, 5, 6, "8adf6a", .10 + .05 * (2 - k), .4, .9, .3, 1)
        if k == 1: t.rais(1.2, -.12, "e0ffa0", 1.0, 4, 34, 1.0, .45)
    f = lisse(.5, .62, bruit(9, 1, 11, 9, 6)); t.couvre(f * lisse(.26, .0, Y + (bruit(2, 0, 4) - .5) * .25), "061208"); t.crete(15, .90, .07, "04100a", 8, ("5ac04a", .2), .12, .6); m = np.zeros((H, L), np.float32)
    for _ in range(420): x, h = r.random() * R, .03 + r.random() * .09; s = (r.random() - .5) * .05; cv2.fillPoly(m, [np.round(np.float32([(x - .004, 1), (x + s, 1 - h), (x + .004, 1)]) * (L / R, H) * 16).astype(np.int32)], 1., cv2.LINE_AA, 4)
    t.couvre(m, "030b06"); return t.braises(4, 90, "e4ff9a", 1.2, .2).fini(1.0)
def orage():
    t = T("060a16", "16324a", "0e1c30", .5); n = bruit(3, 1, 4, 6, 7, .55); m = bruit(13, 1, 7, 9, 6, .55); t.ajoute(lisse(.35, .85, n) * lisse(.75, .3, Y), "5a7ca8", .8).ajoute(-lisse(.45, .8, m) * lisse(.6, .2, Y), "2a3c58", .8)
    t.halo(1.2, .2, .28, "9ac8ff", .9, 1.3, .7).eclair(5, 1.2, .1, .74, "bfe0ff", 1.1, 2.2).eclair(8, 1.45, .12, .7, "8ab8ff", .5, 1.2).eclair(15, .9, .14, .72, "8ab8ff", .35, 1)
    t.crete(7, .72, .28, "10202f", 5, ("6aa8d8", .32), .16, .55).crete(8, .82, .2, "0a1520", 6, ("4a90c8", .22), .14, .55); r = np.random.default_rng(2); q = []
    for x, h in ((1.02, .22), (1.12, .30), (1.29, .27), (1.4, .2), (.92, .14)): w = .022; k = (r.random() - .5) * .03; q.append([(x - w, .96), (x - w * .8 + k, .96 - h * .95), (x + k, .96 - h), (x + w * .7 + k, .96 - h * .9), (x + w, .96)])
    t.formes(q, "0a131c", (-3, 1, "a8dcff"), .8); z = np.zeros((H, L), np.float32)
    for x, h in ((1.12, .30), (1.29, .27)):
        for j in range(3): y = .96 - h * .7 + j * .05; cv2.polylines(z, [np.round(np.float32([(x - .008, y), (x + .006, y + .01), (x - .006, y + .02), (x + .008, y + .03)]) * (L / R, H) * 16).astype(np.int32)], False, 1., S, cv2.LINE_AA, 4)
    t.ajoute(z + flou(z, 5) * 3, "5ad0ff", 1.2).crete(9, .95, .05, "05090e", 6); p = np.zeros((H, L), np.float32)
    for _ in range(900): x, y = r.random() * L, r.random() * H; l = (6 + r.random() * 16) * S; cv2.line(p, (int(x), int(y)), (int(x - l * .22), int(y + l)), float(.2 + .5 * r.random()), 1, cv2.LINE_AA)
    return t.ajoute(p, "9ac0e8", .35).fini(1.1)
def sang():
    t = T("1c0608", "c8421c", "6a1410", .55); t.halo(1.16, .60, .3, "ffb060", 1.2, 1.7, .7).disque(1.16, .56, .15, "ffb878", 1.1).nuages(3, 3, 12, "3a0a0c", -1.6, .42, .7, .05, .7, .55).nuages(5, 5, 16, "ff6a3a", .35, .5, .8, .2, .66)
    t.crete(5, .70, .1, "5a1410", 5, ("ff7a4a", .28), .12).crete(6, .80, .09, "2c090a", 6, ("e0482a", .24), .12); r = np.random.default_rng(8); q, b = [], []
    for k in range(46): x = r.random() * R; h = .1 + r.random() * .16; s = (r.random() - .5) * .05; y = .93; q += [[(x - .002, y), (x + s - .0015, y - h), (x + s + .0015, y - h), (x + .002, y)], [(x + s - .006, y - h + .006), (x + s * 1.25, y - h - .035), (x + s + .006, y - h + .006)]]
    for x, h, l in ((.93, .40, .11), (1.36, .48, .14), (1.58, .34, .09), (.52, .30, .07)):
        q.append([(x - .004, .95), (x - .003, .95 - h), (x + .003, .95 - h), (x + .004, .95)]); w = [(x + .003, .95 - h + .01)] + [(x + l * u, .95 - h + .02 + math.sin(u * 5 + x * 9) * .014 * (1 + u)) for u in np.linspace(.1, 1, 9)] + [(x + l * .84, .95 - h + .075)] + [(x + l * u, .95 - h + .125 + math.sin(u * 5 + x * 9) * .014 * (1 + u)) for u in np.linspace(1, .1, 9)] + [(x + .003, .95 - h + .12)]; b.append(w)
    t.formes(b, "4a0a0c", (2, 2, "ff7a50"), .6).formes(q, "120405", (-1.5, 1, "ff8a50"), .4).crete(11, .93, .05, "0c0304", 9, None, .1, .6); return t.braises(3, 120, "ff9a5a", 1.0, .1).fini(.95)
def acier():
    t = T("0a121c", "5a7488", "24384a", .55); t.nuages(3, 3, 9, "8aa4b8", .5, .45, .85, .0, .6).halo(1.2, .42, .4, "cfe4f4", .7, 1.5, .8); t.crete(4, .62, .22, "2a4052", 4, ("a0bed0", .3), .2, .55)
    def tour(x, l, h, c): d = l / 2.31; return [[(x - l, 1), (x - l, 1 - h), (x + l, 1 - h), (x + l, 1)], [(x - l * 1.18, 1 - h + .03), (x - l * 1.18, 1 - h - .02), (x + l * 1.18, 1 - h - .02), (x + l * 1.18, 1 - h + .03)]] + [[(x - l * 1.18 + k * d * 1.18, 1 - h - .015), (x - l * 1.18 + k * d * 1.18, 1 - h - .05), (x - l * 1.18 + (k + .62) * d * 1.18, 1 - h - .05), (x - l * 1.18 + (k + .62) * d * 1.18, 1 - h - .015)] for k in range(5)]
    def mur(x0, x1, y): return [[(x0, 1), (x0, y), (x1, y), (x1, 1)]] + [[(x, y + .01), (x, y - .03), (x + .022, y - .03), (x + .022, y + .01)] for x in np.arange(x0, x1, .042)]
    t.formes(tour(1.14, .07, .66, 0) + tour(.94, .045, .5, 0) + tour(1.36, .05, .54, 0) + mur(.7, 1.62, .62), "22343f", (-3, 1, "d8ecf8"), .55).nuages(31, 5, 6, "8aa8bc", .3, .35, .9, .6, .95)
    t.formes(tour(.78, .06, .42, 0) + tour(1.58, .075, .47, 0) + mur(.3, 1.8, .74), "101c26", (-3, 1, "b8d4e4"), .5); pt = arche(1.18, .98, .055, .17); t.formes([pt], "ffb860").ajoute(flou(t.m, 14), "ff9a40", 1.2)
    f = [[(x, y), (x, y - .03), (x + .007, y - .03), (x + .007, y)] for x, y in ((1.12, .5), (1.165, .44), (.945, .6), (1.36, .58), (.78, .68), (1.57, .62), (1.6, .7))]; t.formes(f, "ffc880").ajoute(flou(t.m, 7), "ffa040", 2.2); return t.crete(12, .97, .04, "070c11", 7).braises(4, 60, "e0f0ff", .5, 0, .7).fini(.95)
def lune():
    t = T("030817", "2a4a8a", "0f2150", .6).etoiles(8, 700, 1, .8); x, y = 1.2, .36; r_ = .19; d = np.hypot(X - x, Y - y); t.halo(x, y, .32, "8ab0ff", .9).couvre(lisse(r_ + .002, r_ - .002, d), "000000"); cr = lisse(.42, .72, bruit(5, 1, 11, 6, 5)); t.ajoute(lisse(r_ + .002, r_ - .002, d) * (1.25 - .55 * cr), "dce8ff", .9)
    t.nuages(3, 3, 14, "5a7ac0", .5, .5, .8, .3, .6).crete(5, .68, .16, "1a2f60", 4, ("7a9ee0", .32), .14, .5, .8, .05).crete(6, .8, .12, "0c1836", 5, ("5a80d0", .22), .12, .5, .9, .09).crete(7, .92, .06, "050b1c", 5, None, .1, .5, .9, .16)
    r = np.random.default_rng(12); q = []
    def branche(x, y, a, l, e, n):
        x1, y1 = x + math.cos(a) * l, y - math.sin(a) * l; p = (math.sin(a) * e, math.cos(a) * e); q.append([(x - p[0], y - p[1]), (x1 - p[0] * .6, y1 - p[1] * .6), (x1 + p[0] * .6, y1 + p[1] * .6), (x + p[0], y + p[1])])
        if n: [branche(x1, y1, a + s, l * (.66 + r.random() * .2), e * .6, n - 1) for s in ((-.5 - r.random() * .4), (.4 + r.random() * .5))]
    branche(1.60, 1, 1.75, .2, .02, 7); return t.formes(q, "040813", (2, 1, "8ab0ff"), .35).braises(4, 80, "bcd4ff", 1.0, .3).fini(1.0)
def ruse():
    t = T("06101a", "1e4a40", "0e2630", .55).etoiles(4, 300, .7, .5); t.halo(1.38, .22, .2, "9affc8", .5).disque(1.38, .2, .045, "e8fff0", 1.1).nuages(6, 3, 8, "3a9a78", .45, .45, .9, .2, .8); r = np.random.default_rng(11)
    for k, (c, n, y, h, lb) in enumerate((("1c4644", 15, .72, .2, .3), ("0e2a2e", 10, .82, .26, .45), ("050f14", 6, .97, .3, .5))):
        q, f = [], []
        for i in range(n):
            x = (i + r.random() * .6) / n * R; l = R / n * (.45 + r.random() * .25); b = y - h * (.35 + r.random() * .5); p = l * (.6 + r.random() * .5); q += [[(x - l, 1), (x - l, b), (x - l * 1.12, b + .006), (x, b - p), (x + l * 1.12, b + .006), (x + l, b), (x + l, 1)]]
            if r.random() < .6: cx = x + l * .5; q.append([(cx - .012, b), (cx - .012, b - p * .85), (cx + .012, b - p * .85), (cx + .012, b)])
            for _ in range(2 + k):
                if r.random() < .5: u, v = x + (r.random() - .5) * l * 1.2, b + .03 + r.random() * .1; f.append([(u, v), (u, v + .026), (u + .014, v + .026), (u + .014, v)])
        t.formes(q, c, (3, 2, "7affc0"), lb * .8)
        if f and k < 2: t.formes(f, "ffd27a").ajoute(flou(t.m, 6), "ffae4a", 2)
        t.nuages(40 + k, 4, 7, "4adf9a", .22 - .05 * k, .4, .9, .55, 1)
    return t.braises(5, 70, "a8ffd0", .8, .3).fini(1.05)
def gangre():
    t = T("050c06", "1c4a10", "0e260c", .5); t.nuages(3, 3, 5, "4ab01c", .7, .45, .9, 0, .7).nuages(7, 6, 8, "020603", -1.0, .45, .8, 0, .5).halo(1.16, .62, .3, "9aff3a", 1.1, 1.3, .8)
    r = np.random.default_rng(5); q = []
    for x, h in ((1.16, .74), (1.0, .5), (1.33, .56), (.82, .34), (1.5, .4), (1.64, .54), (.5, .22), (.3, .28)):
        w = .035 + h * .05; k = (1 if x < 1.16 else -1) * h * .10; g = [(x - w * 1.5, 1), (x - w * .75, 1 - h * .4), (x - w * .5 + k * .5, 1 - h * .75), (x + k * 1.6, 1 - h), (x + w * .15 + k * .7, 1 - h * .72), (x + w * .7, 1 - h * .4), (x + w * 1.5, 1)]; q.append(g)
        for s in (-1, 1): y = 1 - h * (.4 + r.random() * .3); q.append([(x + s * w * .3, y + .05), (x + s * w * 2.0, y - .02), (x + s * w * 2.2, y - .10), (x + s * w * 1.5, y - .01), (x + s * w * .3, y - .01)])
    t.formes(q, "060d06", (-3, 1, "a0ff40"), .8); f = np.clip(1 - np.abs(bruit(31, 0, 8, 12, 5) - .5) * 10, 0, 1) ** 2; t.ajoute(f * t.m * lisse(.25, .8, Y), "8aff20", .8).crete(9, .86, .1, "040804", 6, ("6adf20", .3), .14); t.ajoute((f + flou(f, 5) * .7) * lisse(.88, .97, Y), "9aff30", 1.4); return t.braises(6, 150, "b4ff5a", 1.3, .1).fini(1.0)
def savane():
    t = T("3a1430", "ffb048", "c8502c", .55); t.halo(1.18, .62, .4, "ffd070", .9, 1.5, .8).disque(1.18, .57, .17, "ffe0a0", 1.2).nuages(3, 3, 16, "7a2438", -.6, .5, .8, .05, .5).nuages(5, 4, 18, "ffb070", .3, .55, .85, .1, .55)
    t.crete(5, .70, .07, "a04a30", 3, ("ffb060", .3), .1).crete(6, .77, .05, "5c2420", 4, ("ff9048", .25), .1); r = np.random.default_rng(4); m = np.zeros((H, L), np.float32); q = []
    for x, y, h in ((1.47, .92, .40), (.95, .83, .19), (.62, .80, .12), (1.68, .84, .2), (.30, .84, .17)):
        w = h * .025; q.append([(x - w * 1.6, y), (x - w + h * .05, y - h * .5), (x + h * .12, y - h * .9), (x + h * .14, y - h * .9), (x + w + h * .06, y - h * .5), (x + w * 1.6, y)]); q.append([(x + h * .04, y - h * .45), (x - h * .22, y - h * .86), (x - h * .2, y - h * .87), (x + h * .07, y - h * .5)])
        for _ in range(46): u = (r.random() - .5); cv2.ellipse(m, (int((x + .03 * h + u * h * 1.25) / R * L), int((y - h * (.93 + .10 * (1 - (2 * u) ** 2) * r.random())) * H)), (int(h * .11 * L / R), int(h * .035 * H)), 0, 0, 360, 1., -1, cv2.LINE_AA)
    t.crete(8, .86, .04, "2a0f12", 5).formes(q, "1c090c", (-2, 1, "ffb060"), .4).couvre(m, "1c090c"); g = np.zeros((H, L), np.float32)
    for _ in range(1300): x, h = r.random() * R, .02 + r.random() * .075; s = .012 + r.random() * .02; cv2.fillPoly(g, [np.round(np.float32([(x - .002, 1), (x + s, 1 - h), (x + .002, 1)]) * (L / R, H) * 16).astype(np.int32)], 1., cv2.LINE_AA, 4)
    return t.couvre(g, "120608").braises(3, 70, "ffe0a0", .8, .3).fini(.8)
def cretes():
    t = T("0a1c2c", "e8a070", "3a6a7c", .5); t.halo(1.16, .56, .35, "ffc890", .8, 1.7, .6).nuages(3, 3, 14, "ffd0a8", .35, .5, .85, .1, .5); 
    for k, (y, a, c, f, b) in enumerate(((.54, .30, "5a8490", .35, 0), (.64, .26, "3a606c", .32, 0), (.73, .2, "214450", .28, .8), (.83, .14, "102a34", .22, .9), (.94, .08, "06141a", 0, .95))): t.crete(50 + k, y, a, c, 4 + k // 2, ("ffc8a0" if k < 2 else "9ad0d8", f) if f else None, .16, .53, b, .025 + .028 * k)
    r = np.random.default_rng(3); q = []
    for x, y, e in ((1.0, .24, .022), (1.06, .27, .015), (.94, .29, .013), (1.4, .18, .018)): q.append([(x - e * 1.6, y - e * .6), (x - e * .7, y - e * .5), (x, y), (x + e * .7, y - e * .6), (x + e * 1.6, y - e * .4), (x + e * .6, y - e * .28), (x, y + e * .3), (x - e * .6, y - e * .2)])
    return t.formes(q, "0c2028").braises(4, 50, "ffe8c8", .6).fini(.85)
# --- Lieux des écrans ---
def forge():
    """La forge la nuit : foyer voûté, hotte, enclume éclairée par derrière, outils pendus."""
    t = T("120b0a", "24120c", "120a08", .6); br = bruit(3, 1, 18, 14, 5); x, yb = .93, .80; d = np.hypot((X - x) * .9, (Y - .60) * 1.1)
    # Mur : joints à peine marqués, chaque pierre a sa teinte.
    y = np.floor(Y * 13); j = np.minimum((Y * 13) % 1, 1 - (Y * 13) % 1); u = X * 6.2 + (y % 2) * .5; k = np.minimum(np.minimum(u % 1, 1 - u % 1) * 2, j); r = np.random.default_rng(6); ton = r.random((16, 16)).astype(np.float32)[y.astype(int) % 16, np.floor(u).astype(int) % 16]
    mur = (.66 + .34 * lisse(.0, .11, k)) * (.62 + .42 * br) * (.78 + .34 * ton); t.ajoute(mur * np.exp(-(d / .50) ** 1.4), "c0562a", .62).ajoute(mur, "3a2a28", .22)
    # Encadrement en claveaux, puis le creux du foyer.
    a = arche(x, yb, .235, .50, 40, 1.0); g = [[(p - x) * 1.26 + x, (q - yb) * 1.15 + yb] for p, q in a]; t.formes([g], "1c100d", (0, 2, "ff9a58"), .55); cadre = t.m
    an = np.arctan2(yb - .20 - Y, X - x); cl = np.abs(((an / math.pi * 15) % 1) - .5); t.ajoute(cadre * lisse(.5, .44, cl) * (.5 + .5 * br) * np.exp(-d / .34), "8a4426", .55); t.formes([a], "1a0503"); m = t.m
    # Lit de braises et flammes.
    f = bruit(8, 1, 10, 6, 6); fl = np.exp(-(((X - x) / .17) ** 2)) * lisse(.40, .80, Y + (f - .5) * .34)
    t.ajoute(m * np.exp(-(((X - x) / .23) ** 2 + ((Y - .80) / .30) ** 2)), "ff5a14", 1.0).ajoute(m * fl * lisse(.35, .8, f), "ff8a2a", .9).ajoute(m * np.exp(-(((X - x) / .13) ** 2 + ((Y - .79) / .07) ** 2)), "ffd890", 1.5)
    # Halo sans bord : la lumière sort du foyer et retombe sur le sol.
    t.halo(x, .66, .42, "ff5a1c", .34).halo(x, .62, .16, "ff9a4a", .22); t.ajoute(lisse(.90, .93, Y) * np.exp(-((X - x) / .34) ** 2) * (.6 + .6 * br), "d8622a", .42)
    t.formes([[(x - .315, yb), (x + .315, yb), (x + .315, yb + .03), (x + .30, yb + .03), (x + .30, .96), (x - .30, .96), (x - .30, yb + .03), (x - .315, yb + .03)]], "1c0f0c", (0, 2, "d8743a"), .45).ajoute(t.m * (.5 + .6 * br) * np.exp(-d / .3), "7a3a20", .4)
    # Sol, billot, enclume : une seule silhouette, éclairée par derrière.
    e = [(.752, .772), (.80, .757), (1.045, .757), (1.045, .792), (1.01, .806), (.985, .812), (.968, .835), (.968, .858), (1.002, .884), (1.002, .90), (.858, .90), (.858, .884), (.892, .858), (.892, .835), (.872, .815), (.83, .806), (.785, .79)]
    q = [[(0, .955), (R, .945), (R, 1), (0, 1)], e, [(.835, .90), (1.025, .90), (1.04, 1), (.82, 1)]]
    # Marteau posé, outils pendus à la barre.
    q += [[(.972, .757), (.972, .727), (1.018, .727), (1.018, .757)], [(1.018, .746), (1.018, .738), (1.10, .742), (1.10, .749)]]
    # Les outils pendus sont plus loin : moins noirs, un peu flous.
    loin = [[(.30, .062), (.30, .050), (1.78, .050), (1.78, .062)]]
    for xx, l, o in ((.40, .16, 0), (.465, .22, 1), (.53, .13, 2), (1.40, .15, 2), (1.47, .24, 1), (1.54, .18, 0), (1.61, .27, 2)):
        loin.append([(xx - .0028, .05), (xx - .0028, .06 + l), (xx + .0028, .06 + l), (xx + .0028, .05)]); b = .06 + l
        if o == 0: loin.append([(xx - .026, b), (xx - .026, b + .034), (xx + .020, b + .034), (xx + .030, b + .017), (xx + .020, b)])
        elif o == 1: loin += [[(xx - .004, b), (xx - .018, b + .05), (xx - .012, b + .12), (xx - .007, b + .12), (xx - .011, b + .05), (xx + .001, b)], [(xx + .004, b), (xx + .018, b + .05), (xx + .012, b + .12), (xx + .007, b + .12), (xx + .011, b + .05), (xx - .001, b)]]
        else: loin.append([(xx - .011, b), (xx - .013, b + .10), (xx, b + .125), (xx + .013, b + .10), (xx + .011, b)])
    t.formes(loin, "1a0d0a", None, 1, 2.6)
    t.formes(q, "090505", (0, 2.4, "ffa860"), .75); return t.braises(5, 150, "ffb050", 1.3, .15).fini(.92)
def coffre():
    t = T("0c0a08", "1c140a", "14100a", .5); x, y = 1.22, .48; d = np.hypot(X - x, Y - y); a = np.arctan2(Y - y, X - x); br = bruit(4, 1, 22, 16, 5); t.ajoute((.5 + br) * np.exp(-d / .5), "8a6a34", .45)
    def met(r0, r1, c, rel, f=1): m = lisse(r0 - .002, r0 + .002, d) * lisse(r1 + .002, r1 - .002, d); u = (d - r0) / (r1 - r0); l = .35 + .5 * np.clip(-np.cos(a - .9) * (1 - 2 * u) * rel + .3, 0, 1.4) + .25 * np.abs(np.sin(a * 2.5 + 1)) ** 6; t.couvre(m, "000000"); t.ajoute(m * l * (.8 + .4 * br), c, f)
    met(0, .43, "4a3a22", .2, .5); met(.36, .43, "c89a4a", 1.3, .9); met(.24, .352, "6a5230", .5, .55); met(.225, .24, "ffd080", 1, .9); met(.11, .222, "7a5c30", .6, .55); met(.095, .11, "ffd080", 1, 1.0)
    for k in range(18): b = k * math.pi / 9; t.formes([regulier(x + math.cos(b) * .395, y + math.sin(b) * .395, .013, 14)], "a07a3a", (1.5, 1.5, "ffe6a8"), .9)
    q = []
    for k in range(6): b = k * math.pi / 3 + .3; u = (math.cos(b), math.sin(b)); v = (-u[1] * .011, u[0] * .011); q.append([(x + u[0] * .02 + v[0], y + u[1] * .02 + v[1]), (x + u[0] * .20 + v[0], y + u[1] * .20 + v[1]), (x + u[0] * .20 - v[0], y + u[1] * .20 - v[1]), (x + u[0] * .02 - v[0], y + u[1] * .02 - v[1])]); q.append(regulier(x + u[0] * .20, y + u[1] * .20, .02, 16))
    t.formes(q + [regulier(x, y, .05, 24)], "8a6a38", (2, 2, "fff0c0"), .9); t.halo(x + .43, y, .10, "ffc860", 1.1, .5, 3).rais(x + .43, y, "ffd070", .5, 4, 24, .5, .45); r = np.random.default_rng(6); m = np.zeros((H, L), np.float32); z = np.zeros((H, L), np.float32)
    for _ in range(1500):
        u = r.random() * R; h = (.05 + .11 * np.exp(-((u - 1.5) / .2) ** 2) + .07 * np.exp(-((u - .92) / .14) ** 2)) * lisse(.55, .9, np.float32(u)); v = 1.01 - r.random() * h
        if h > .01: p = (int(u / R * L), int(v * H)); s = r.random(); cv2.ellipse(m, p, (7 * S // 2, max(2, int(3.4 * S / 2 * (.4 + s)))), r.random() * 40 - 20, 0, 360, float(.25 + .6 * s), -1, cv2.LINE_AA); cv2.ellipse(z, p, (7 * S // 2, max(2, int(3.4 * S / 2 * (.4 + s)))), 0, 180, 300, float(s), 1, cv2.LINE_AA)
    t.couvre(np.clip(m * 9, 0, 1), "1a1004").ajoute(m, "e0a030", .6).ajoute(z, "fff0b0", .9); return t.braises(4, 60, "ffe0a0", .9, .2, .8).fini(1.0)
def poste():
    t = T("2a3c78", "ffc8a0", "d88a98", .6); x, y = 1.28, .58; t.halo(x, y, .35, "ffe0a8", .9, 1.4, .8).disque(x, y, .06, "fff4d8", 1.1).rais(x, y, "ffe0b0", .35, 3, 20, .9, .45)
    for k, (yy, c, cb) in enumerate(((.60, "b87a98", "ffd8c0"), (.70, "8a6494", "ffc8b8"), (.80, "5c4c80", "f0a8b0"), (.90, "342f5c", "c08aa8"))):
        l = yy - np.abs(ligne(60 + k, 9 + k, 6, .5)) * .14 - np.maximum(0, ligne(70 + k, 3, 2)) * .16; l = cv2.GaussianBlur(l[None], (0, 0), 3 * S)[0]; m = lisse(-.004, .012, Y - l[None]); t.couvre(m * .96, c); e = Y - l[None]; t.ajoute(m * np.exp(-np.clip(e, 0, 9) / .022) * (.6 + .5 * bruit(80 + k, 1, 12)), cb, .75).ajoute(m * np.clip(e / .15, 0, 1) * bruit(90 + k, 1, 7, 9), cb, .12)
    r = np.random.default_rng(4); q, b = [], []
    for _ in range(15): px, py = .75 + r.random() * .95, .1 + r.random() * .42; e = .010 + r.random() ** 2 * .035; an = (r.random() - .5) * 1.0; ca, sa = math.cos(an), math.sin(an); f = lambda u, v: (px + (u * ca - v * sa) * e, py + (u * sa + v * ca) * e); q.append([f(-1, -.62), f(1, -.62), f(1, .62), f(-1, .62)]); b.append([f(-1, -.62), f(1, -.62), f(0, .16)])
    return t.formes(q, "f4e4d4", (-2, -1, "ffffff"), .5).formes(b, "c8a8a0", (0, -1.5, "ffffff"), .4).braises(3, 40, "fff0d8", .5).fini(.62, .5, .45)
def portail():
    t = T("0a0a1a", "2c1c50", "181236", .5).etoiles(3, 350, .7, .6); t.nuages(4, 3, 6, "5a4ab0", .5, .45, .9, .05, .8).crete(3, .72, .2, "221c48", 5, ("8a7ae0", .25), .15, .55); x, y = 1.18, .48; d = np.hypot((X - x) * 1.0, (Y - y) * .92); a = np.arctan2(Y - y, X - x); sp = .5 + .5 * np.sin(a * 5 + np.log(d + .02) * 9 + (bruit(6, 0, 6) - .5) * 5); m = lisse(.255, .245, d)
    t.couvre(m, "0c0830").ajoute(m * (sp ** 2.2) * (.4 + 1.2 * np.exp(-d / .12)), "7ab0ff", 1.4).ajoute(m * (1 - sp) ** 3 * lisse(.05, .25, d), "c05aff", 1.0).halo(x, y, .06, "f0f4ff", 1.6).ajoute(flou(m, 60), "6a7cff", 1.0); r = np.random.default_rng(7); q = []
    for k in range(21):
        b = math.pi * (.86 + 1.28 * k / 20); e = .055 + r.random() * .018; w = math.pi * 1.28 / 20 * .47; ri, re = .262, .262 + e; q.append([(x + math.cos(b - w) * ri, y + math.sin(b - w) * ri * 1.08), (x + math.cos(b - w) * re, y + math.sin(b - w) * re * 1.08), (x + math.cos(b + w) * re * 1.01, y + math.sin(b + w) * re * 1.08), (x + math.cos(b + w) * ri, y + math.sin(b + w) * ri * 1.08)])
    for s in (-1, 1): q.append([(x + s * .24, .98), (x + s * .235, .58), (x + s * .335, .56), (x + s * .37, .98)])
    t.formes(q, "1c1a34", (2 if True else 0, 2, "a8c0ff"), .7); u = np.zeros((H, L), np.float32)
    for k in range(1, 20, 2): b = math.pi * (.86 + 1.28 * k / 20); cv2.circle(u, (int((x + math.cos(b) * .292) / R * L), int((y + math.sin(b) * .292 * 1.08) * H)), int(5 * S), 1., S, cv2.LINE_AA)
    t.ajoute(u + flou(u, 5) * 2.4, "8ad0ff", 1.0); q = [[(x - w, yy + .035), (x - w, yy), (x + w, yy), (x + w, yy + .035)] for w, yy in ((.36, .84), (.44, .87), (.54, .905))]; t.formes(q[::-1], "15132a", (0, 3, "8aa8ff"), .5).crete(9, .95, .05, "080713", 6)
    q = []
    for px, h in ((1.05, .12), (1.11, .135), (1.24, .125), (1.30, .115), (1.18, .13)): yy = .955; q += [regulier(px, yy - h, h * .13, 14), [(px - h * .26, yy), (px - h * .2, yy - h * .72), (px - h * .08, yy - h * .88), (px + h * .08, yy - h * .88), (px + h * .2, yy - h * .72), (px + h * .26, yy)]]
    for px, l in ((1.085, .2), (1.275, .19)): q.append([(px - .002, .96), (px - .002, .96 - l), (px + .002, .96 - l), (px + .002, .96)])
    return t.formes(q, "05040c", (0, 2, "a8c8ff"), .9).braises(5, 90, "b8d0ff", 1.1, .1).fini(1.0)
def ciel():
    t = T("030612", "24305e", "0a1230", .6).etoiles(3, 1500, 1, .95); u = (X - 1.0) * .82 + (Y - .4) * .95; n = bruit(5, 0, 6, 6, 6); n = np.clip(n, 0, 1.2); sb = 1 - .8 * np.exp(-((u + .01) / .045) ** 2) * lisse(.42, .75, bruit(9, 1, 8, 8, 6)); t.ajoute(np.exp(-(u / .17) ** 2) * (.25 + n) * sb, "7a8ae0", .6).ajoute(np.exp(-(u / .07) ** 2) * n * sb, "ffc8e0", .55)
    t.halo(1.35, .92, .34, "ff9a5a", .5, 1.5, .6).crete(4, .78, .16, "141c3c", 4, ("6a7cc0", .25), .15, .5).crete(6, .88, .12, "0a0f24", 3, None, .1, .5, .7, .06); x, y = 1.34, .93; l = .93 + ligne(8, 3, 4) * .02; t.couvre(lisse(-.002, .002, Y - l[None]), "05070f"); r = np.random.default_rng(3)
    t.halo(x, y - .02, .035, "ffd080", 2.6, 1, 1.5).halo(x, y, .12, "ff8a3a", 1.3, 1.6, .8); t.formes([[(x - .02, y), (x - .012, y - .04), (x - .004, y - .025), (x, y - .075), (x + .007, y - .03), (x + .014, y - .045), (x + .02, y)]], "ffe0a0"); q = []
    for px, h, s in ((1.18, .085, 1), (1.235, .078, 1), (1.45, .085, -1), (1.505, .075, -1), (1.27, .11, 1)): q += [regulier(px + s * .006, y - h, h * .17, 14), [(px - h * .42, y + .012), (px - h * .36, y - h * .35), (px - h * .16, y - h * .82), (px + h * .18, y - h * .82), (px + h * .34, y - h * .35), (px + h * .5, y + .012)]]
    t.formes([p for p in q], "07070e"); m = t.m; g = np.exp(-np.hypot(X - x, Y - y) / .16); t.ajoute(np.clip(m - np.where(X < x, np.roll(m, -3 * S, 1), np.roll(m, 3 * S, 1)), 0, 1) * g, "ffa050", 3.5); return t.braises(4, 26, "ffb060", 1.3, .6).fini(1.0, .4)
def prairie():
    t = T("1c5ab0", "ffc070", "58a8d8", .55); t.halo(1.35, .34, .4, "ffe49a", .8, 1.3, .8).nuages(3, 3, 8, "ffe8d0", .34, .5, .8, .05, .45).rais(1.42, .16, "fff0c0", .3, 6, 22, 1, .45); t.crete(3, .52, .26, "8ab0b8", 4, ("fff0d0", .35), .16, .55); g = t.l; t.ajoute(lisse(.5, .7, bruit(8, 1, 16, 20)) * lisse(0, .01, Y - g[None]) * lisse(.1, .0, Y - g[None]), "ffffff", .35)
    t.crete(4, .62, .12, "5c9080", 4, ("fff0c0", .3), .12, .5, .6, .03).crete(5, .72, .09, "3c7450", 3, ("ffe890", .32), .12, .45, .5, .045).crete(6, .80, .06, "2c5c34", 3, ("ffe070", .35), .14, .4); r = np.random.default_rng(3); g = np.zeros((H, L), np.float32); f = np.zeros((H, L), np.float32)
    for _ in range(2600): x, y = r.random() * R, .82 + r.random() ** .7 * .2; h = .012 + (y - .8) * .22 * r.random(); s = (r.random() - .3) * .02; cv2.fillPoly(g, [np.round(np.float32([(x - .0016, y), (x + s, y - h), (x + .0016, y)]) * (L / R, H) * 16).astype(np.int32)], float(.3 + .7 * r.random()), cv2.LINE_AA, 4)
    for _ in range(170): x, y = r.random() * R, .84 + r.random() * .15; cv2.circle(f, (int(x / R * L), int(y * H)), int((1 + (y - .82) * 14) * S * .6), float(.5 + .5 * r.random()), -1, cv2.LINE_AA)
    return t.ajoute(g, "a8d83a", .45).ajoute(f, "ffd8a0", .7).braises(5, 60, "fff8d8", .8, .3).fini(.72, .5, .4)
def camp():
    t = T("060b18", "3a3450", "14203c", .55).etoiles(6, 380, .8, .7); t.halo(1.5, .2, .16, "b8ccff", .35).disque(1.5, .19, .035, "eef4ff", 1).crete(5, .60, .2, "1c2848", 4, ("7a8cc0", .28), .16, .52, .8, .05).crete(6, .74, .12, "0e162c", 5, ("5a6aa0", .2), .12, .5, .95, .12); x, y = 1.16, .90
    t.halo(x, y, .32, "ff8a3a", .9, 1.6, .6); t.crete(8, .88, .03, "120e14", 3); t.ajoute(lisse(.86, .9, Y) * np.exp(-(((X - x) / .4) ** 2 + ((Y - .93) / .09) ** 2)), "ff8a40", .8)
    for tx, e, s in ((.80, .24, 1), (1.56, .27, -1)): t.formes([[(tx - e, .93), (tx, .93 - e * 1.35), (tx + e, .93)]], "3a2018", (-s * 3, 1, "ffa060"), .7); m = t.m; t.ajoute(m * np.exp(-np.abs(X - x) / .28), "ff8a48", .5).formes([[(tx - e * .02 + s * e * .1, .93), (tx + s * .01, .93 - e * 1.1), (tx + s * e * .42, .93)]], "140808"); t.formes([[(tx - .003, .93 - e * 1.3), (tx - .012, .93 - e * 1.47), (tx + .012, .93 - e * 1.47), (tx + .003, .93 - e * 1.3)]], "0a0508")
    f = [[(x - .045, y + .01), (x - .035, y - .06), (x - .018, y - .035), (x - .008, y - .15), (x + .008, y - .075), (x + .018, y - .11), (x + .03, y - .04), (x + .045, y + .01)]]; t.formes(f, "ff9030", None, 1, 1.4).ajoute(flou(t.m, 9), "ff8a30", 1.6).ajoute(flou(t.m, 40), "ff7a28", 1.8); t.formes([[(x + (a - x) * .5, y + (b - y) * .62) for a, b in f[0]]], "fff0b8", None, 1, 1.2)
    t.formes([[(x - .075, y + .025), (x + .06, y - .015), (x + .068, y), (x - .068, y + .04)], [(x + .075, y + .025), (x - .06, y - .015), (x - .068, y), (x + .068, y + .04)]], "160a08", (0, 2, "ffb060"), .8); return t.braises(5, 60, "ffb060", 1.6, .3).fini(.95, .5)
def biblio():
    t = T("140c22", "1c1022", "22142e", .5); x = 1.18; t.halo(x, .42, .3, "c89aff", 1.1, 1, 1.3); r = np.random.default_rng(4)
    for k in range(5, -1, -1):
        e = .34 + .16 * k; pr = 5 - k; c0 = k * .1
        for s in (-1, 1):
            x0, x1 = x + s * (.10 + (.08 + k * .062) * (k + 1) * .55), x + s * (.10 + (.08 + (k + 1) * .064) * (k + 2) * .55); h0, h1 = .52 * e + .02, .52 * (e + .16) + .02; p = [(x0, .5 - h0), (x1, .5 - h1), (x1, .5 + h1), (x0, .5 + h0)]; lum = 1 - k * .13; t.formes([p], np.float32(C("2a1a30") * lum * .9), (s * 2, 1, "c8a0ff"), .35)
            for j in range(8):
                v0, v1 = (j + .12) / 8, (j + .92) / 8; u = .05
                while u < .93:
                    w = .018 + r.random() * .035; ht = .55 + r.random() * .4; f = lambda a, b: (x0 + (x1 - x0) * a, (.5 - h0 - (h1 - h0) * a) + (2 * h0 + 2 * (h1 - h0) * a) * b); b0 = v1 - (v1 - v0) * ht; cc = C(("7a3c3a", "3c4a80", "6a5428", "4a2c6a", "2c5c58", "8a6a40")[r.integers(6)]) * (.25 + .5 * r.random()) * lum
                    cv2_m = np.zeros((1, 1)); pts = np.round(np.float32([f(u, b0), f(min(.96, u + w), b0), f(min(.96, u + w), v1), f(u, v1)]) * (L / R, H) * 16).astype(np.int32); cv2.fillPoly(t.i, [pts], tuple(float(z) for z in cc), cv2.LINE_AA, 4); u += w * 1.08
    t.formes([arche(x, .66, .10, .36)], "e8d0ff").ajoute(flou(t.m, 30), "b88aff", 1.4).ajoute(flou(t.m, 100), "9a6aff", 1.3).rais(x, .34, "d8b8ff", .5, 6, 26, .9, .45); m = np.zeros((H, L), np.float32)
    for _ in range(22): u, v = .75 + r.random() * .9, .12 + r.random() * .6; e = .006 + r.random() * .008; t.formes([[(u - e * .5, v), (u - e * .5, v + e * 3), (u + e * .5, v + e * 3), (u + e * .5, v)]], "d8c0a0").halo(u, v - e * .8, e * .9, "fff0b0", 2.2, .7, 1.4).halo(u, v - e, e * 5, "ffb860", .55)
    return t.braises(7, 60, "e8d0ff", .8).fini(.95)
def carte():
    t = T("0c2422", "0a1a1c", "12302c", .5); h = flou(bruit(5, 0, 4, 3, 4, .36), 5); g = np.hypot(cv2.Sobel(h, cv2.CV_32F, 1, 0), cv2.Sobel(h, cv2.CV_32F, 0, 1)) + 1e-5; mer = lisse(.43, .42, h); gx, gy = cv2.Sobel(h, cv2.CV_32F, 1, 0), cv2.Sobel(h, cv2.CV_32F, 0, 1); t.ajoute((1 - mer) * np.clip(.5 + (gx + gy) * 40, .1, 1.3), "3a7a5c", .3).ajoute(mer, "0c2c40", .8)
    for pas, e, f in ((.06, .8, .1), (.12, 1.2, .24)): q = np.abs(((h + 9) / pas) % 1 - .5) * pas; t.ajoute(np.clip(1.3 - (pas / 2 - q) / (g * e), 0, 1) * (1 - mer * .85), "8af0c8", f)
    t.ajoute(np.clip(1.4 - np.abs(h - .425) / (g * 2.2), 0, 1), "d8ffe8", .42).ajoute(np.exp(-np.abs(h - .425) / .012) * mer, "4ac0b0", .16); gr = np.minimum(np.abs((X * 6) % 1 - .5), np.abs((Y * 6) % 1 - .5)); t.ajoute(np.clip(1 - (.5 - np.maximum(np.abs((X * 6) % 1 - .5), np.abs((Y * 6) % 1 - .5))) / .006, 0, 1), "5ac0a0", .16)
    p = [(.80, .72), (.92, .62), (1.02, .64), (1.12, .50), (1.24, .46), (1.34, .34), (1.46, .30)]; m = np.zeros((H, L), np.float32); xs = np.interp(np.linspace(0, 6, 90), range(7), [a for a, _ in p]); ys = np.interp(np.linspace(0, 6, 90), range(7), [b for _, b in p]); xs, ys = [np.convolve(np.pad(v, 6, "edge"), np.ones(13) / 13, "valid") for v in (xs, ys)]
    for i in range(0, 88, 3): cv2.line(m, (int(xs[i] / R * L), int(ys[i] * H)), (int(xs[i + 1] / R * L), int(ys[i + 1] * H)), 1., 2 * S, cv2.LINE_AA)
    t.ajoute(m + flou(m, 5) * 2, "ffd070", 1.2).halo(1.46, .30, .05, "ffd070", 1.2).ajoute(np.exp(-((np.hypot(X - 1.46, Y - .30) - .035) / .002) ** 2), "ffe8a8", 1.0); cx, cy, rr = 1.58, .76, .13; d = np.hypot(X - cx, Y - cy); [t.ajoute(np.exp(-((d - z) / .0014) ** 2), "8af0c8", .7) for z in (rr, rr * .92, rr * .4)]
    q = []
    for k in range(8): b = k * math.pi / 4 - math.pi / 2; l = rr * (.88 if k % 2 == 0 else .5); q.append([(cx + math.cos(b) * l, cy + math.sin(b) * l), (cx + math.cos(b + .5) * rr * .13, cy + math.sin(b + .5) * rr * .13), (cx, cy), (cx + math.cos(b - .5) * rr * .13, cy + math.sin(b - .5) * rr * .13)])
    return t.formes(q, "6ac8a4", (2, 1, "ffffff"), .5).braises(5, 40, "c8ffe8", .6).fini(1.0)
def marche():
    t = T("120c1c", "3a2018", "241628", .5).etoiles(4, 250, .6, .4); r = np.random.default_rng(6)
    for k, (c, n, y) in enumerate((("2a1c2c", 12, .52), ("1a1018", 8, .6))):
        q, f = [], []
        for i in range(n):
            x = (i + r.random() * .5) / n * R; l = R / n * .5; b = y - .1 - r.random() * .16; q.append([(x - l, 1), (x - l, b), (x - l * 1.1, b), (x, b - l * (.8 + r.random() * .6)), (x + l * 1.1, b), (x + l, b), (x + l, 1)])
            for _ in range(3): u, v = x + (r.random() - .5) * l * 1.3, b + .03 + r.random() * .12; f.append([(u, v), (u, v + .03), (u + .016, v + .03), (u + .016, v)])
        t.formes(q, c, (2, 2, "ff9a60"), .3).formes(f, "ffb860").ajoute(flou(t.m, 6), "ff8a30", 1.6)
    t.halo(1.15, .78, .4, "ff9a48", .8, 1.6, .7)
    for x, l, c in ((.72, .15, "8a2c2c"), (1.10, .18, "b07a2c"), (1.48, .17, "2c5c6a")):
        y = .60; bd = []; n = 8
        for k in range(n): a, b = x - l + k * 2 * l / n, x - l + (k + 1) * 2 * l / n; a2, b2 = x - l * 1.2 + k * 2.4 * l / n, x - l * 1.2 + (k + 1) * 2.4 * l / n; cc = C(c) * .9 if k % 2 else C("d8c0a0") * .55; t.formes([[(a, y - .02), (b, y - .02), (b2, y + .07), ((a2 + b2) / 2, y + .092), (a2, y + .07)]], cc)
        t.formes([[(x - l * 1.1, .95), (x - l * 1.1, y + .06), (x - l * 1.06, y + .06), (x - l * 1.06, .95)], [(x + l * 1.06, .95), (x + l * 1.06, y + .06), (x + l * 1.1, y + .06), (x + l * 1.1, .95)]], "1c0f0c", (2, 0, "ffb060"), .6).ajoute((np.abs(X - x) < l * 1.05) * lisse(.66, .69, Y) * lisse(.95, .8, Y), "ff9a40", .42).formes([[(x - l * 1.12, .96), (x - l * 1.12, .82), (x + l * 1.12, .82), (x + l * 1.12, .96)]], "24120e", (0, 3, "ffb868"), .9)
        t.formes([regulier(x + (k - 3) * l * .3, .815 - (k % 2) * .012, .017, 14) for k in range(7)], C(("c85030", "d8a040", "6a9a40")[int(x * 10) % 3]) * .7, (2, 2, "ffe0a0"), .6)
    m = np.zeros((H, L), np.float32)
    for a, b, ya, yb in ((.2, .9, .2, .34), (.9, 1.7, .34, .16), (.5, 1.35, .1, .22)):
        for u in np.linspace(0, 1, 12): x, y = a + (b - a) * u, ya + (yb - ya) * u + .09 * math.sin(u * math.pi); e = .011; t.formes([[(x - e, y), (x - e * .7, y - e), (x + e * .7, y - e), (x + e, y), (x + e * .7, y + e * 1.6), (x - e * .7, y + e * 1.6)]], "ffc870").halo(x, y, .035, "ff9a3c", .75)
        [cv2.line(m, *[(int((a + (b - a) * v) / R * L), int((ya + (yb - ya) * v + .09 * math.sin(v * math.pi) - .012) * H)) for v in (u, u + .02)], 1., S, cv2.LINE_AA) for u in np.arange(0, 1, .02)]
    return t.couvre(m * .8, "0c0608").crete(5, .96, .02, "0c0607", 5).braises(3, 60, "ffd090", 1.0, .2).fini(.9)
def couture():
    """L'atelier de couture au crépuscule : fenêtre ronde, étoffes pendues, bobines, mannequin."""
    t = T("150d18", "2a171c", "1c1118", .55); br = bruit(12, 1, 26, 8, 4); x, y = .935, .46
    t.ajoute((.4 + br) * np.exp(-np.hypot(X - x, Y - y) / .5), "5a3440", .7)
    d = np.hypot(X - x, Y - y); v = lisse(.345, .34, d); ciel = np.clip((Y - .12) / .7, 0, 1)
    t.couvre(v, C("2a3a78")[None, None] * (1 - ciel[..., None]) + C("f0a888")[None, None] * ciel[..., None]).ajoute(v * lisse(.5, .85, bruit(5, 1, 7, 9, 5)), "ffc8b0", .35).halo(x + .1, y - .1, .03, "fff4e0", .9)
    b = []
    for a in (0, math.pi / 4, math.pi / 2, 3 * math.pi / 4): u = (math.cos(a) * .345, math.sin(a) * .345); n = (-math.sin(a) * .0035, math.cos(a) * .0035); b.append([(x - u[0] + n[0], y - u[1] + n[1]), (x + u[0] + n[0], y + u[1] + n[1]), (x + u[0] - n[0], y + u[1] - n[1]), (x - u[0] - n[0], y - u[1] - n[1])])
    t.formes(b, "170e12", (2, 2, "ffb890"), .5); an = lisse(.336, .340, d) * lisse(.378, .374, d); t.couvre(an, "2e1a16").ajoute(an * np.clip(.5 - np.sin(np.arctan2(Y - y, X - x)) * .6, 0, 1), "a86a48", .5); t.ajoute(flou(v, 60), "f0906a", .35)
    r = np.random.default_rng(9)
    # Étoffes pendues : plis verticaux, bas ondulé.
    for x0, l, h, c in ((.02, .20, .66, "5c2436"), (.22, .13, .52, "8a5a34"), (.345, .12, .60, "2c4a56"), (1.36, .14, .58, "7a2c3e"), (1.49, .12, .70, "b08850"), (1.60, .18, .62, "34305e")):
        u = (X - x0) / l; f = r.random() * 6; bas = h + .012 * np.sin(u * 9 + f) + .02 * u; m = lisse(-.01, .01, u) * lisse(1.01, .99, u) * lisse(bas + .003, bas - .003, Y)
        pli = .5 + .5 * np.sin(u * 6.28 * 3.4 + f + .5 * np.sin(Y * 5 + f)); pr = np.clip(1.25 - np.abs(X - x) * .8, .25, 1); t.couvre(m, C(c)[None, None] * ((.22 + .85 * pli ** 1.5) * pr)[..., None]); t.ajoute(m * lisse(bas - .03, bas, Y), "ffd0a0", .10)
    q = [[(0, .045), (0, .03), (R, .03), (R, .045)]]; t.formes(q, "120a0b", (0, 2, "d08a60"), .5)
    # Table, bobines, mannequin.
    q = [[(.42, .90), (.42, .872), (1.45, .872), (1.45, .90)], [(.47, 1), (.47, .9), (.50, .9), (.50, 1)], [(1.37, 1), (1.37, .9), (1.40, .9), (1.40, 1)], [(0, .985), (R, .985), (R, 1), (0, 1)]]
    m = 1.62; q += [regulier(m, .60, .018, 14), [(m - .012, .615), (m + .012, .615), (m + .016, .65), (m + .075, .675), (m + .07, .74), (m + .043, .80), (m + .066, .87), (m + .05, .885), (m - .05, .885), (m - .066, .87), (m - .043, .80), (m - .07, .74), (m - .075, .675), (m - .016, .65)], [(m - .005, .885), (m + .005, .885), (m + .005, .97), (m + .06, .99), (m - .06, .99), (m - .005, .97)]]
    t.formes(q, "0e0709", (-2, 2, "ff9a70"), .7)
    for k, xx in enumerate((.50, .545, .585, 1.20, 1.25, 1.295, 1.335)):
        c = ("c04a4a", "d8b060", "4a8a9a", "e0d0b0", "8a5ab0", "c8703a", "5a8a5a")[k]; h = .040 + .012 * (k % 3); t.formes([[(xx - .014, .872), (xx - .014, .872 - h), (xx + .014, .872 - h), (xx + .014, .872)]], C(c) * .55, (-1.5, 1, "ffe0c0"), .5).formes([[(xx - .018, .872), (xx - .018, .866), (xx + .018, .866), (xx + .018, .872)], [(xx - .018, .876 - h), (xx - .018, .87 - h), (xx + .018, .87 - h), (xx + .018, .876 - h)]], "2a1812", (0, 1, "ffc890"), .5)
    return t.braises(11, 70, "ffd8b0", .8, .1, .8).fini(.95)
def alchimie():
    """Le laboratoire : voûte de pierre, chaudron qui luit, fioles sur les étagères."""
    t = T("070d10", "10201c", "0a1614", .55); x, yb = .935, .93; br = bruit(21, 1, 20, 13, 5); d = np.hypot(X - x, Y - .7)
    v = np.floor(Y * 13); j = np.minimum((Y * 13) % 1, 1 - (Y * 13) % 1); u = (X * 6.5 + (v % 2) * .5) % 1; k = np.minimum(np.minimum(u, 1 - u) * 2, j); mur = lisse(.02, .10, k) * (.45 + .8 * br)
    t.ajoute(mur * np.exp(-d / .42), "4a9a78", .55).ajoute(mur, "22302e", .35); a = arche(x, yb, .36, .74, 28, 1.15); t.formes([[(p - x) * 1.14 + x, (q - yb) * 1.08 + yb] for p, q in a], "101b1a", (2, -2, "7ad0a0"), .4).formes([a], "06100f"); m = t.m
    f = bruit(18, 1, 6, 9, 6); t.ajoute(m * lisse(.42, .95, f) * lisse(.15, .8, Y), "3ad08a", .5).ajoute(m * np.exp(-((X - x) / .16) ** 2 - ((Y - .74) / .22) ** 2), "9affb0", .8).ajoute(flou(m, 60), "2aa070", .25)
    q = [[(x + math.cos(b) * .135, .82 + math.sin(b) * .105) for b in np.linspace(-.25, math.pi + .25, 30)], [(x - .15, .80), (x - .15, .782), (x + .15, .782), (x + .15, .80)], [(x - .10, .90), (x - .075, .91), (x - .10, .975), (x - .115, .975)], [(x + .10, .90), (x + .075, .91), (x + .10, .975), (x + .115, .975)], [(0, .97), (R, .965), (R, 1), (0, 1)]]
    t.formes(q, "060b0b", (0, 3, "a8ffc0"), .8); el = np.exp(-(((X - x) / .125) ** 2 + ((Y - .779) / .012) ** 2) ** 2); t.ajoute(el, "c8ffc0", 1.2)
    r = np.random.default_rng(31)
    for x0, x1, y in ((.03, .42, .26), (.03, .42, .50), (.03, .42, .74), (1.40, 1.75, .70), (1.40, 1.75, .88)):
        t.formes([[(x0 - .015, y + .016), (x0 - .015, y), (x1 + .015, y), (x1 + .015, y + .016)]], "0c0f0d", (0, 2, "88c8a0"), .4); xx = x0 + .02
        while xx < x1 - .01:
            l = .012 + r.random() * .013; h = .045 + r.random() * .07; c = ("4ad08a", "d8a040", "5a9ae0", "c05ac0", "d85a4a", "a0d850")[r.integers(6)]; pr = np.clip(1.2 - abs(xx - x) * 1.0, .28, .9)
            g = [(xx - l, y), (xx - l, y - h * .55), (xx - l * .35, y - h * .72), (xx - l * .35, y - h), (xx + l * .35, y - h), (xx + l * .35, y - h * .72), (xx + l, y - h * .55), (xx + l, y)]
            t.formes([g], C(c) * .22 * pr, (1.5, 1, "e8fff0"), .5 * pr); n = y - h * (.2 + r.random() * .3); t.ajoute(t.m * lisse(n - .004, n + .004, Y), c, .55 * pr); xx += l * 2 + .008 + r.random() * .02
    return t.nuages(22, 5, 7, "5ae0a0", .16, .5, .9, .1, .8).braises(12, 110, "b0ffc0", 1.1, .15).fini(.95)
TOUS = [feu, givre, arcane, sacre, ombre, nature, orage, sang, acier, lune, ruse, gangre, savane, cretes, forge, coffre, poste, portail, ciel, prairie, camp, biblio, carte, marche, couture, alchimie]
def fait(n):
    D.mkdir(exist_ok=True); im = globals()[n](); cv2.imwrite(str(D / (n + ".png")), im[..., ::-1]); from PIL import Image; Image.fromarray(im).save(D / (n + ".tga")); (D / (n + ".png")).unlink(); return n, im
if __name__ == "__main__":
    a = sys.argv[1:]; pl = a.pop(a.index("--planche") + 1) if "--planche" in a else None; a = [x for x in a if x != "--planche"] or [f.__name__ for f in TOUS]; cv2.setNumThreads(2)
    with mp.Pool(6) as b: r = b.map(fait, a, 1)
    if pl:
        n = 3; k = np.zeros((360 * ((len(r) + n - 1) // n), 640 * n, 3), np.uint8)
        for i, (_, im) in enumerate(r): k[i // n * 360:i // n * 360 + 360, i % n * 640:i % n * 640 + 640] = cv2.resize(im, (640, 360), interpolation=cv2.INTER_AREA)
        cv2.imwrite(pl, k[..., ::-1])
    print(len(r), "décors")
