# Dessine un écran de test à partir de la liste produite par RENDU() dans simule.lua. numpy + OpenCV, à n'importe quelle échelle.
import os, re, pathlib
from functools import lru_cache
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont, ImageOps
cv2.setNumThreads(1)
P = pathlib.Path(__file__).resolve().parents[1]
ADDON = pathlib.Path(os.environ.get("BIGILUA_ADDON") or P / "addon/BIGILUA")
DEFAUT = "Jost-Medium.ttf"
W, H = 1920, 1080

# --- Listes venues de Lua -------------------------------------------------
SIMPLES = ("genre", "l", "b", "r", "t", "a", "e", "texte", "taille", "align", "inter", "image", "unique", "ombre", "epais", "melange", "rotation", "police", "contour", "dist", "angle", "fade", "quart")
def liste(t): return [t[i] for i in range(1, len(t) + 1)] if t else None
def aplatis(o):
    """Une entrée de RENDU() (table lupa) en dictionnaire Python simple, prêt pour pickle."""
    d = {}
    for k, v in o.items():
        if k in SIMPLES: d[k] = v
        elif k in ("c", "cl", "ligne", "tc", "plein"): d[k] = liste(v)
        elif k == "degrade": d[k] = (v[1], liste(v[2]), liste(v[3]))
        elif k == "m": d[k] = [liste(m) for m in v.values()]
    return d

# --- Texte ------------------------------------------------------------------
@lru_cache(None)
def fichier_police(chemin):
    n = str(chemin or "").replace("/", "\\").split("\\")[-1]
    f = ADDON / "Fonts" / n
    if n and n.lower().endswith((".ttf", ".otf")) and "BIGILUA" in str(chemin):
        if not f.exists(): raise FileNotFoundError("police absente : %s" % f)
        return str(f)
    return str(ADDON / "Fonts" / DEFAUT)
@lru_cache(None)
def police(t, chemin=None): return ImageFont.truetype(fichier_police(chemin), max(1, round(t * 4) / 4))
MARQUE = 0xE000  # un caractère privé par image insérée dans le texte
@lru_cache(20000)
def analyse(txt):
    """Texte du jeu : retire les codes, garde la couleur de chaque lettre et les images |T...|t."""
    pur, teintes, images, c, i = [], [], [], None, 0
    while i < len(txt):
        s = txt[i:]
        m = re.match(r"\|c([0-9a-fA-F]{8})", s)
        if m: v = m.group(1); c = tuple(int(v[k:k + 2], 16) for k in (2, 4, 6)); i += 10; continue
        if s.startswith("|r"): c = None; i += 2; continue
        m = re.match(r"\|T(.*?)\|t", s) or re.match(r"\|A(.*?)\|a", s)
        if m: pur.append(chr(MARQUE + len(images))); teintes.append(c); images.append(m.group(1).split(":")[0]); i += m.end(); continue
        m = re.match(r"\|H.*?\|h|\|h", s)
        if m: i += m.end(); continue
        if s.startswith("|n"): pur.append("\n"); teintes.append(c); i += 2; continue
        pur.append(txt[i]); teintes.append(c); i += 1
    return "".join(pur), teintes, images
@lru_cache(60000)
def longueur(s, t, chemin=None):
    k = sum(ord(x) >= MARQUE and ord(x) < MARQUE + 256 for x in s)
    if k: s = "".join(x for x in s if not MARQUE <= ord(x) < MARQUE + 256)
    return police(t, chemin).getlength(s) + k * t * 1.02
@lru_cache(20000)
def coupe(pur, t, w, chemin=None):
    """Lignes (début, fin) d'un texte replié à la largeur w."""
    out, base = [], 0
    for l in pur.split("\n"):
        a = 0; n = len(l)
        while True:
            if not w or longueur(l[a:], t, chemin) <= w + .5: out.append((base + a, base + n)); break
            fin = None
            for m in re.finditer(r" |$", l[a:]):
                if longueur(l[a:a + m.start()], t, chemin) > w: break
                fin = m.start()
            if not fin:
                fin = 1
                while a + fin < n and longueur(l[a:a + fin + 1], t, chemin) <= w: fin += 1
                out.append((base + a, base + a + fin)); a += fin
            else: out.append((base + a, base + a + fin)); a += fin + (1 if l[a + fin:a + fin + 1] == " " else 0)
            if a >= n: break
        base += n + 1
    return out
@lru_cache(60000)
def mesure(txt, t, w, i, chemin=None):
    pur = analyse(txt)[0]; l = coupe(pur, t, w, chemin)
    return max(longueur(pur[a:b], t, chemin) for a, b in l), len(l) * t * 1.2 + (len(l) - 1) * i
@lru_cache(4000)
def glyphes(s, t, chemin, contour):
    f = police(t, chemin); k = 1 if contour else 0
    x0, y0, x1, y1 = f.getbbox(s, stroke_width=k)
    if x1 <= x0 or y1 <= y0: return None
    m = Image.new("L", (int(x1 - x0) + 3, int(y1 - y0) + 3)); ImageDraw.Draw(m).text((1 - x0, 1 - y0), s, font=f, fill=255)
    g = np.asarray(m, np.float32) / 255
    b = None
    if contour: m = Image.new("L", m.size); ImageDraw.Draw(m).text((1 - x0, 1 - y0), s, font=f, fill=255, stroke_width=1); b = np.asarray(m, np.float32) / 255
    return g, b, int(x0) - 1, int(y0) - 1

# --- Images -------------------------------------------------------------------
@lru_cache(None)
def icones(): return sorted((P / "maquettes/icones").glob("*.*"))
@lru_cache(None)
def visages(): return sorted((P / "maquettes/visages").glob("*.jpg"))
@lru_cache(400)
def source(nom):
    """(couleurs ou None si tout blanc, opacité), en 0..1."""
    if nom.startswith("CARTE:"): im = Image.open(pathlib.Path(os.environ["BIGILUA_CARTE"]) / (nom[6:] + ".blp"))
    elif nom.startswith("ICONE:"): im = Image.open(icones()[int(nom[6:]) % len(icones())])
    elif nom.startswith("VISAGE:"): im = Image.open(visages()[int(nom[7:])])
    elif nom.startswith("MODELE:"): im = Image.open(P / "tests/modeles" / (nom[7:] + ".png"))
    else:
        f = ADDON / next((d for d in ("Decors", "Procs", "Zones") if (ADDON / d / (nom + ".tga")).exists()), "Images") / nom
        if not f.suffix: f = f.with_name(f.name + ".tga") if f.with_name(f.name + ".tga").exists() else f.with_name(f.name + ".png")
        if (ADDON / "Decors" / (nom + ".blp")).exists(): f = ADDON / "Decors" / (nom + ".blp")
        if not f.exists(): f = pathlib.Path(os.environ.get("BIGITOOLS_ADDON", P.parent / "BigiTools/addon/BigiTools")) / (nom if nom.endswith(".tga") else nom + ".tga")
        if not f.exists(): raise FileNotFoundError("image absente de l'addon : %s" % f)
        im = Image.open(f)
    a = np.asarray(im.convert("RGBA"), np.float32) / 255
    return (None if a[..., :3].min() > .995 else a[..., :3].copy()), a[..., 3].copy()
def taille(a, w, h):
    if a.shape[1] == w and a.shape[0] == h: return a
    return cv2.resize(a, (w, h), interpolation=cv2.INTER_AREA if a.shape[1] >= w and a.shape[0] >= h else cv2.INTER_LINEAR)
TRANCHE = re.compile(r"^(?:[rd]?coin|[rd]?bord|pan|filet)(\d+)$")
def pose(nom, w, h, e, tc):
    c, a = source(nom)
    m = TRANCHE.match(nom); marge = 30 if nom == "ombre" else int(m.group(1)) if m else 0
    if marge:
        d = max(1, min(round(marge * e), w // 2, h // 2)); ih, iw = a.shape
        xs, ys, X, Y = (0, marge, iw - marge, iw), (0, marge, ih - marge, ih), (0, d, w - d, w), (0, d, h - d, h)
        out = np.zeros((h, w), np.float32)
        for i in range(3):
            for j in range(3):
                if X[i + 1] > X[i] and Y[j + 1] > Y[j] and xs[i + 1] > xs[i] and ys[j + 1] > ys[j]: out[Y[j]:Y[j + 1], X[i]:X[i + 1]] = taille(a[ys[j]:ys[j + 1], xs[i]:xs[i + 1]], X[i + 1] - X[i], Y[j + 1] - Y[j])
        return None, out
    if tc:
        l, r, t, b = tc; fx, fy = l > r, t > b; l, r, t, b = min(l, r), max(l, r), min(t, b), max(t, b); ih, iw = a.shape
        x0, x1, y0, y1 = max(0, l * iw), min(iw, r * iw), max(0, t * ih), min(ih, b * ih)
        M = np.float32([[(x1 - x0) / w, 0, x0 + (x1 - x0) / w / 2 - .5], [0, (y1 - y0) / h, y0 + (y1 - y0) / h / 2 - .5]])
        # Réduction : d'abord une moyenne, sinon l'image scintille.
        x0, x1, y0, y1 = int(round(x0)), max(int(round(x0)) + 1, int(round(x1))), int(round(y0)), max(int(round(y0)) + 1, int(round(y1)))
        a = a[y0:y1, x0:x1]; c = c[y0:y1, x0:x1] if c is not None else None
        if fx: a = a[:, ::-1]; c = c[:, ::-1] if c is not None else None
        if fy: a = a[::-1]; c = c[::-1] if c is not None else None
        a = np.ascontiguousarray(a); c = np.ascontiguousarray(c) if c is not None else None
    return (taille(c, w, h) if c is not None else None), taille(a, w, h)
@lru_cache(700)
def petite(nom, w, h, e, tc): return pose(nom, w, h, e, tc)
def texture(nom, w, h, e, tc=None): return (petite if w * h < 200000 else pose)(nom, w, h, e, tc)
def tourne(c, a, r):
    h, w = a.shape; k, s = abs(np.cos(r)), abs(np.sin(r)); W2, H2 = int(np.ceil(w * k + h * s)) + 2, int(np.ceil(w * s + h * k)) + 2
    M = cv2.getRotationMatrix2D(((w - 1) / 2, (h - 1) / 2), np.degrees(r), 1); M[0, 2] += (W2 - w) / 2; M[1, 2] += (H2 - h) / 2
    if c is not None: q = cv2.warpAffine(c * a[..., None], M, (W2, H2), flags=cv2.INTER_LINEAR)
    a = cv2.warpAffine(a, M, (W2, H2), flags=cv2.INTER_LINEAR)
    return (q / np.maximum(a, 1e-4)[..., None] if c is not None else None), a
@lru_cache(300)
def modele(nom, w, h, angle):
    """Personnage entier, pieds en bas, centré dans le cadre ; l'angle ne fait que l'amincir un peu."""
    c, a = source(nom); ih, iw = a.shape; k = min(h / ih, w * 1.5 / iw); nw, nh = max(1, round(iw * k * (1 - .14 * abs(np.sin(angle))))), max(1, round(ih * k))
    c, a = taille(c, nw, nh), taille(a, nw, nh)
    if np.cos(angle) < 0: c, a = c[:, ::-1], a[:, ::-1]
    C, A = np.zeros((h, w, 3), np.float32), np.zeros((h, w), np.float32); x = (w - nw) // 2; g, d = max(0, x), min(w, x + nw)
    C[h - nh:, g:d] = c[:, g - x:d - x]; A[h - nh:, g:d] = a[:, g - x:d - x]
    return C, A
@lru_cache(8)
def visage(i, w, h):
    return np.asarray(ImageOps.fit(Image.open(visages()[i]).convert("RGB"), (w, h), Image.LANCZOS), np.float32) / 255, np.ones((h, w), np.float32)
@lru_cache(4)
def decor(e, public):
    im = Image.open(os.environ.get("BIGILUA_DECOR") or P / "maquettes/decor/decor.jpg").convert("RGB").resize((round(W * e), round(H * e)), Image.LANCZOS)
    a = np.asarray(im, np.float32)
    if public: a = cv2.GaussianBlur(a, (0, 0), 8 * e) * .9
    return a

# --- Composition ----------------------------------------------------------------
def fond(im, x0, y0, c, a, rgb, add, boite):
    """Pose une tuile (couleurs ou None, opacité) en x0, y0, coupée à la boîte visible."""
    h, w = a.shape; X0, Y0, X1, Y1 = max(x0, boite[0]), max(y0, boite[1]), min(x0 + w, boite[2]), min(y0 + h, boite[3])
    if X1 <= X0 or Y1 <= Y0: return
    s = (slice(Y0 - y0, Y1 - y0), slice(X0 - x0, X1 - x0)); a = a[s][..., None]; d = im[Y0:Y1, X0:X1]
    c = (c[s] * rgb if c is not None else rgb) * 255
    if add: d += c * a; np.minimum(d, 255, out=d)
    else: d += (c - d) * a
PIECES = {"Gold": (1, .8, .25), "Silver": (.78, .82, .86), "Copper": (.82, .5, .3)}
def texte(im, o, k, boite):
    t, chemin, op = o["taille"] * o["e"] * k, o.get("police"), o["a"]
    c = o["c"]; base = np.float32(c[:3]); op *= c[3] if len(c) > 3 and c[3] is not None else 1
    x0, x1, y0 = o["l"] * k, o["r"] * k, (H - o["t"]) * k; w = x1 - x0
    if op < .004: return
    pur, teintes, images = analyse(o["texte"])
    # Mesures à la taille d'origine : le repli ne dépend pas de l'échelle du rendu.
    t0, w0 = o["taille"], w / (o["e"] * k); add = o.get("melange") == "ADD"
    if o.get("unique"):
        if longueur(pur, t0, chemin) > w0 + 1:
            n = len(pur)
            while n and longueur(pur[:n] + "...", t0, chemin) > w0: n -= 1
            pur, teintes = pur[:n] + "...", teintes[:n] + [teintes[n - 1] if n else None] * 3
        ls = [(0, len(pur))]
    else: ls = coupe(pur, t0, w0 + 1 if o["t"] - o["b"] > t0 * o["e"] * 1.5 else 0, chemin)
    f = police(t, chemin); asc, desc = f.getmetrics(); haut = (t * 1.2 - (asc + desc)) / 2
    omb = o.get("ombre"); omb = 1 if omb is None else omb; dec = max(1, round(o["e"] * k))
    for i, (a, b) in enumerate(ls):
        l = longueur(pur[a:b], t, chemin); al = o.get("align"); x = x1 - l if al == "RIGHT" else x0 if al == "LEFT" else (x0 + x1 - l) / 2
        y = y0 + haut + i * (t * 1.2 + (o.get("inter") or 0) * o["e"] * k)
        j = a
        while j < b:
            n = j + 1
            if MARQUE <= ord(pur[j]) < MARQUE + 256:
                nom, d = images[ord(pur[j]) - MARQUE], max(2, round(t * .94)); Y = round(y0 + i * t * 1.2 + (t * 1.2 - d) / 2); p = next((v for q, v in PIECES.items() if q in nom), None)
                if p or not (nom.isdigit() or "BIGILUA" in nom): cc, aa = None, piece(d); p = np.float32(p or (.75, .7, .9))
                else: cc, aa = texture("ICONE:" + nom if nom.isdigit() else nom.replace("/", "\\").split("\\")[-1], d, d, 1); p = np.float32((1, 1, 1))
                fond(im, round(x), Y, cc, aa * op, p, False, boite); x += t * 1.02; j = n; continue
            while n < b and teintes[n] == teintes[j] and not MARQUE <= ord(pur[n]) < MARQUE + 256: n += 1
            s = pur[j:n]; g = glyphes(s, t, chemin, o.get("contour"))
            if g:
                m, bord, dx, dy = g; X, Y = round(x + dx), round(y + dy); rgb = base if teintes[j] is None else np.float32(teintes[j]) / 255
                if omb and not add: fond(im, X + dec, Y + dec, None, m * op * omb, np.zeros(3, np.float32), False, boite)
                if bord is not None: fond(im, X, Y, None, bord * op, np.zeros(3, np.float32), False, boite)
                fond(im, X, Y, None, m * op, rgb, add, boite)
            x += longueur(s, t, chemin); j = n
@lru_cache(20)
def piece(d):
    m = Image.new("L", (d * 4, d * 4)); ImageDraw.Draw(m).ellipse((2, 2, d * 4 - 3, d * 4 - 3), fill=255); return np.asarray(m.resize((d, d), Image.LANCZOS), np.float32) / 255
def pente(d, w, h):
    q = np.linspace(0, 1, w if d[0] == "HORIZONTAL" else h, dtype=np.float32)
    if d[0] != "HORIZONTAL": q = q[::-1]
    a, b = np.float32(d[1]), np.float32(d[2]); g = a + (b - a) * q[:, None]
    g = g[None] if d[0] == "HORIZONTAL" else g[:, None]
    return g[..., :3], np.broadcast_to(g[..., 3], (h, w))
def element(im, o, k, VISAGE):
    HH, WW = im.shape[:2]; boite = (0, 0, WW, HH); cl = o.get("cl")
    if cl: boite = (max(0, round(cl[0] * k)), max(0, round((H - cl[3]) * k)), min(WW, round(cl[2] * k)), min(HH, round((H - cl[1]) * k)))
    if boite[2] <= boite[0] or boite[3] <= boite[1]: return
    g = o["genre"]
    if g == "texte": return texte(im, o, k, boite)
    c = [1 if v is None else v for v in (o.get("c") or [1, 1, 1])] + [1, 1, 1, 1]; c = c[:4] if len(o.get("c") or [1, 1, 1]) > 3 else c[:3] + [1]
    rgb, op, add = np.float32(c[:3]), o["a"] * c[3], o.get("melange") == "ADD"
    if op < .004: return
    if g == "ligne":
        x0, y0, x1, y1 = o["ligne"][0] * k, (H - o["ligne"][1]) * k, o["ligne"][2] * k, (H - o["ligne"][3]) * k; ep = max(.6, o["epais"] * k); m = int(ep) + 3
        X, Y, X1, Y1 = int(min(x0, x1)) - m, int(min(y0, y1)) - m, int(max(x0, x1)) + m, int(max(y0, y1)) + m
        X, Y, X1, Y1 = max(X, boite[0] - m), max(Y, boite[1] - m), min(X1, boite[2] + m), min(Y1, boite[3] + m)
        if X1 <= X or Y1 <= Y or np.hypot(x1 - x0, y1 - y0) < .5: return
        xx, yy = np.meshgrid(np.arange(X, X1, dtype=np.float32) + .5, np.arange(Y, Y1, dtype=np.float32) + .5); dx, dy = x1 - x0, y1 - y0; n = np.hypot(dx, dy)
        u, v = ((xx - x0) * dx + (yy - y0) * dy) / n, np.abs((xx - x0) * dy - (yy - y0) * dx) / n
        a = np.clip(ep / 2 + .5 - v, 0, 1) * np.clip(np.minimum(u, n - u) + .5, 0, 1); d = o.get("degrade"); cc = None
        if d: q = np.clip(u / n, 0, 1)[..., None]; q = np.float32(d[1]) + (np.float32(d[2]) - np.float32(d[1])) * q; cc, a, rgb = q[..., :3], a * q[..., 3], np.ones(3, np.float32)
        return fond(im, X, Y, cc, (a * op).astype(np.float32), rgb, add, boite)
    x0, y0, x1, y1 = round(o["l"] * k), round((H - o["t"]) * k), round(o["r"] * k), round((H - o["b"]) * k)
    # Un trait plus fin qu'un pixel reste visible, comme en jeu.
    if x1 == x0 and o["r"] - o["l"] > .3: x1 += 1
    if y1 == y0 and o["t"] - o["b"] > .3: y1 += 1
    w, h, nom, tc = x1 - x0, y1 - y0, o.get("image"), o.get("tc"); tc = tuple(tc) if tc else None
    if w <= 0 or h <= 0 or (not o.get("rotation") and (x1 <= boite[0] or y1 <= boite[1] or x0 >= boite[2] or y0 >= boite[3])): return
    if w * h > 4e7: return
    s = str(nom).replace("/", "\\")
    if g == "aplat" or "WHITE8X8" in s: cc, a = None, np.ones((h, w), np.float32)
    elif s == "VISAGE": cc, a = visage(min(VISAGE, len(visages()) - 1), w, h)
    elif s.startswith("MODELE:"): cc, a = modele(s, w, h, round(o.get("angle") or 0, 2))
    elif "BIGILUA" in s or "AddOns\\BigiTools\\" in s:
        n = s.split("\\")[-1]
        if o.get("plein"):  # barre à image : l'image garde sa taille, seule la part remplie se voit
            q = o["plein"]; X0, Y0, X1, Y1 = round(q[0] * k), round((H - q[3]) * k), round(q[2] * k), round((H - q[1]) * k); boite = (max(boite[0], x0), max(boite[1], y0), min(boite[2], x1), min(boite[3], y1)); x0, y0, w, h = X0, Y0, max(1, X1 - X0), max(1, Y1 - Y0)
        if o.get("quart"):  # image couchée d'un quart de tour
            cc, a = texture(n, h, w, o["e"] * k, tc); a = np.ascontiguousarray(np.rot90(a, -1)); cc = np.ascontiguousarray(np.rot90(cc, -1)) if cc is not None else None
        else: cc, a = texture(n, w, h, o["e"] * k, tc)
    elif isinstance(nom, (int, float)) and os.environ.get("BIGILUA_CARTE") and (pathlib.Path(os.environ["BIGILUA_CARTE"]) / ("%d.blp" % nom)).exists():
        n = "CARTE:%d" % nom
        if tc and (tc[1] > 1.001 or tc[2] < -.001):  # image plus petite que son cadre
            iw, ih = max(1, round(w / tc[1])), max(1, round(h / (1 - tc[2]))); q, b = texture(n, iw, ih, 1); cc, a = np.zeros((h, w, 3), np.float32), np.zeros((h, w), np.float32); o0 = h - ih; cc[o0:o0 + ih, :iw], a[o0:o0 + ih, :iw] = (1 if q is None else q)[:h - o0, :w], b[:h - o0, :w]
        else: cc, a = texture(n, w, h, 1, tc)
    elif isinstance(nom, (int, float)) and nom > 1e5: return  # image du client, absente ici
    elif isinstance(nom, (int, float)) or s.isdigit(): cc, a = texture("ICONE:%d" % (int(float(nom)) % len(icones())), w, h, 1, tc)
    else: return  # image de Blizzard : pas dessinée ici
    if o.get("fade") and cc is not None: q = (cc @ np.float32([.3, .59, .11]))[..., None]; cc = cc + (q - cc) * o["fade"]
    d = o.get("degrade")
    if d: gc, ga = pente(d, w, h); cc = np.broadcast_to(gc, (h, w, 3)) if cc is None else cc * gc; a = a * ga; rgb = np.ones(3, np.float32)
    if o.get("rotation"):
        cc, a = tourne(cc, np.ascontiguousarray(a), o["rotation"]); x0, y0 = round((x0 + x1) / 2 - a.shape[1] / 2), round((y0 + y1) / 2 - a.shape[0] / 2); h, w = a.shape
    for m in o.get("m") or ():
        n = str(m[0]).replace("/", "\\").split("\\")[-1]
        mx, my, X1, Y1 = round(m[1] * k), round((H - m[4]) * k), round(m[3] * k), round((H - m[2]) * k); mw, mh = max(1, X1 - mx), max(1, Y1 - my)
        q = texture(n, mw, mh, o["e"] * k)[1] if n and "WHITE8X8" not in n else np.ones((mh, mw), np.float32)
        if len(m) > 5 and m[5]: q = tourne(None, q, m[5])[1]; mx, my = round((mx + X1) / 2 - q.shape[1] / 2), round((my + Y1) / 2 - q.shape[0] / 2); mh, mw = q.shape
        z = np.zeros((h, w), np.float32); u0, v0, u1, v1 = max(x0, mx), max(y0, my), min(x0 + w, mx + mw), min(y0 + h, my + mh)
        if u1 > u0 and v1 > v0: z[v0 - y0:v1 - y0, u0 - x0:u1 - x0] = q[v0 - my:v1 - my, u0 - mx:u1 - mx]
        a = a * z
    fond(im, x0, y0, cc, a * op if op != 1 else a, rgb, add, boite)
FLECHE = ((0, 0), (0, 21), (5, 16.5), (8.5, 24), (12, 22.5), (8.7, 15), (15.5, 15))
def fleche(im, x, y, k, clic):
    s = 4; e = 1.15 * k; m = Image.new("L", (round(26 * e) * s, round(32 * e) * s)); b = m.copy(); p = [((X + 2) * e * s, (Y + 2) * e * s) for X, Y in FLECHE]
    ImageDraw.Draw(b).polygon(p, fill=255, outline=255, width=round(3 * e * s)); ImageDraw.Draw(b).line(p + p[:1], fill=255, width=round(3.4 * e * s), joint="curve"); ImageDraw.Draw(m).polygon(p, fill=255)
    X, Y, boite = round((x - 2) * k), round((H - y - 2) * k), (0, 0, im.shape[1], im.shape[0]); t = (m.width // s, m.height // s)
    if clic is not None:
        r = int((10 + 24 * clic) * k); q = Image.new("L", (r * 2 * s + 8, r * 2 * s + 8)); ImageDraw.Draw(q).ellipse((4, 4, r * 2 * s, r * 2 * s), outline=255, width=max(1, int(2.2 * k * s))); q = np.asarray(q.resize((r * 2 + 2, r * 2 + 2), Image.LANCZOS), np.float32) / 255
        fond(im, round(x * k) - r, round((H - y) * k) - r, None, q * (1 - clic) * .8, np.float32((1, 1, 1)), False, boite)
    for q, c in ((b, .04), (m, 1)): fond(im, X, Y, None, np.asarray(q.resize(t, Image.LANCZOS), np.float32) / 255 * .95, np.float32((c, c, c)), False, boite)
def dessine(liste, echelle=1.0, VISAGE=0, public=False, curseur=None, clic=None):
    im = decor(echelle, public).copy()
    for o in liste: element(im, o, echelle, VISAGE)
    if curseur: fleche(im, curseur[0], curseur[1], echelle, clic)
    return np.clip(im + .5, 0, 255).astype(np.uint8)
def image(a):
    """a = (nom, dossier, VISAGE, liste[, options]). Options : echelle, public, curseur."""
    nom, dossier, VISAGE, liste = a[:4]; o = a[4] if len(a) > 4 else {}
    Image.fromarray(dessine(liste, o.get("echelle", 1.0), VISAGE, o.get("public", bool(os.environ.get("BIGILUA_PUBLIC"))), o.get("curseur"))).save(pathlib.Path(dossier) / (nom + ".png"), compress_level=3)
if __name__ == "__main__":
    import sys, pickle
    for a in pickle.loads(pathlib.Path(sys.argv[1]).read_bytes()): image(a)
