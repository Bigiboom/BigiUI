# Usage : python -B tests/modeles.py. Dessine les personnages factices des rendus (le vrai jeu montre le modèle 3D du joueur).
# Volumes simples éclairés comme de la 3D : chaque pièce a une forme, une normale bombée, une matière.
import pathlib
import numpy as np, cv2
D = pathlib.Path(__file__).resolve().parent / "modeles"
S = 2; W, H = 900 * S, 1300 * S
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
CLE, CONTRE = np.float32((-.5, -.62, .6)), np.float32((.93, -.12, .22))
CLE /= np.linalg.norm(CLE); CONTRE /= np.linalg.norm(CONTRE)
def courbe(pts, n=24):
    """Contour lissé passant par les points (Catmull-Rom), fermé."""
    p = np.float32(pts); out = []
    for i in range(len(p)):
        a, b, c, d = p[i - 1], p[i], p[(i + 1) % len(p)], p[(i + 2) % len(p)]
        for t in np.linspace(0, 1, n, endpoint=False): out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.float32(out)
def forme(pts, lisse=True):
    m = np.zeros((H, W), np.uint8); q = courbe(pts) if lisse else np.float32(pts)
    cv2.fillPoly(m, [np.round(q * S * 16).astype(np.int32)], 255, cv2.LINE_AA, 4); return m.astype(np.float32) / 255
def bruit(n, g):
    r = np.random.default_rng(n).random((H // g + 2, W // g + 2)).astype(np.float32); return cv2.resize(r, (W, H), interpolation=cv2.INTER_CUBIC) - .5
GRAIN = bruit(1, 8) * .5 + bruit(2, 40) * .8 + bruit(3, 3) * .35
class Scene:
    def __init__(s): s.c = np.zeros((H, W, 3), np.float32); s.a = np.zeros((H, W), np.float32)
    def piece(s, m, teinte, rond=60, plis=None, brillant=.15, ombre=.55, grain=.12, contre=(.35, .75, 1.0), force=.9, relief=1.0):
        """m : masque ; rond : largeur du bombé ; plis : relief ajouté (tissu)."""
        k = m > .5; d = cv2.distanceTransform(k.astype(np.uint8), cv2.DIST_L2, 5) / S
        t = np.clip(d / rond, 0, 1); z = np.sqrt(np.clip(1 - (1 - t) ** 2, 0, 1)) * rond * relief
        z = cv2.GaussianBlur(z, (0, 0), 3 * S)
        if plis is not None: z = z + plis
        gx, gy = cv2.Sobel(z, cv2.CV_32F, 1, 0, ksize=5) / 128 * S, cv2.Sobel(z, cv2.CV_32F, 0, 1, ksize=5) / 128 * S
        n = np.dstack((-gx, -gy, np.ones_like(z))); n /= np.linalg.norm(n, axis=2, keepdims=True)
        l = np.clip(n @ CLE, 0, 1); r = np.clip(n @ CONTRE, 0, 1) ** 2.2; h = np.clip(n @ ((CLE + (0, 0, 1)) / np.linalg.norm(CLE + (0, 0, 1))), 0, 1) ** 28
        base = np.float32(teinte) * (1 + grain * GRAIN[..., None] * 2)
        c = base * (.16 + 1.05 * l[..., None] * np.float32((1.0, .94, .84))) + r[..., None] * np.float32(contre) * force * (.25 + base) + h[..., None] * brillant * np.float32((1, .95, .85))
        # Ombre portée sur ce qui est dessous.
        if ombre: o = cv2.GaussianBlur(np.roll(m, (10 * S, 7 * S), (0, 1)), (0, 0), 11 * S) * ombre * s.a; s.c *= (1 - o)[..., None]
        s.c = s.c * (1 - m[..., None]) + c * m[..., None]; s.a = s.a * (1 - m) + m
    def lueur(s, x, y, r, teinte, force, objet=True):
        g = np.exp(-((xx / S - x) ** 2 + (yy / S - y) ** 2) / (2 * r * r)) * force
        if objet: s.c += g[..., None] * np.float32(teinte) * s.a[..., None] * .55
        a = np.clip(g, 0, 1) * (1 - s.a) * .8; s.c = s.c + a[..., None] * np.float32(teinte); s.a = s.a + a
    def fini(s, nom, sol=1255):
        # Le bas se perd dans l'ombre, le haut prend la lumière.
        g = np.clip((yy / S - 250) / 1000, 0, 1); s.c *= (1.1 - .5 * g)[..., None]
        c = np.where(s.a[..., None] > 1e-3, s.c / np.maximum(s.a, 1e-3)[..., None], 0); c = 1 - np.exp(-1.3 * np.clip(c, 0, None)); c = np.clip(c, 0, 1) ** .92
        e = np.exp(-(((xx / S - 450) / 240) ** 2 + ((yy / S - sol) / 17) ** 2) * 1.4) * .6; a = s.a + e * (1 - s.a); c = c * (s.a / np.maximum(a, 1e-3))[..., None]
        # Les halos s'éteignent avant le bord de l'image.
        a = a * np.clip(np.minimum(np.minimum(xx, W - xx), yy) / S / 90, 0, 1) ** .8
        im = np.dstack((c[..., ::-1], a)); im = cv2.resize(im, (W // S, H // S), interpolation=cv2.INTER_AREA); D.mkdir(exist_ok=True)
        cv2.imwrite(str(D / (nom + ".png")), np.clip(im * 255, 0, 255).astype(np.uint8))
def plis(cx, haut, bas, n, amp, evase=1.0, dephase=0.0):
    """Plis de tissu qui tombent en s'évasant depuis (cx, haut)."""
    y = np.clip((yy / S - haut) / (bas - haut), 0, 1); u = (xx / S - cx) / (60 + 190 * evase * y ** 1.15)
    v = np.sin(u * n + dephase + .8 * np.sin(y * 3.1 + u * 2)) + .45 * np.sin(u * n * 2.3 + 1.3 + y * 2)
    return v * amp * (.15 + y ** .8)
def symetrie(pts, cx=450): return pts + [(2 * cx - x, y) for x, y in reversed(pts)]
def anneau(s, x0, x1, y, h, teinte, courbure=14, **k):
    s.piece(forme([(x0, y), ((x0 + x1) / 2, y + courbure), (x1, y), (x1 - 2, y + h), ((x0 + x1) / 2, y + h + courbure), (x0 + 2, y + h)]), teinte, rond=h * .6, brillant=.6, **k)
NUIT, BLEU, CLAIR, OR_, CUIR, PEAU, ACIER = (.075, .10, .20), (.10, .21, .42), (.22, .46, .72), (.80, .55, .22), (.22, .13, .08), (.72, .50, .38), (.42, .48, .56)
def mage():
    s = Scene()
    # Cape derrière.
    s.piece(forme([(352, 330), (280, 470), (232, 720), (196, 980), (176, 1200), (260, 1236), (450, 1215), (640, 1236), (724, 1200), (704, 980), (668, 720), (620, 470), (548, 330)]), NUIT, 90, plis(450, 330, 1240, 15, 8), ombre=0, force=1.5)
    # Bottes.
    for x in (398, 502): s.piece(forme([(x - 34, 1140), (x + 34, 1140), (x + 38, 1215), (x + 46 * (1 if x > 450 else -1) * .5 + 40, 1246), (x - 38, 1248), (x - 38, 1210)]), CUIR, 30)
    # Bâton, tenu à droite de l'image.
    s.piece(forme([(716, 262), (728, 262), (722, 740), (712, 1244), (698, 1244), (708, 740)], False), (.30, .19, .11), 8, brillant=.35, ombre=.3)
    # Robe : jupe évasée, plis profonds.
    s.piece(forme([(384, 610), (350, 760), (312, 940), (276, 1120), (262, 1206), (350, 1232), (450, 1240), (550, 1232), (638, 1206), (624, 1120), (588, 940), (550, 760), (516, 610)]), BLEU, 110, plis(450, 560, 1240, 11, 10, .85), grain=.1)
    # Pan central brodé et ses lisérés d'or.
    s.piece(forme([(408, 640), (398, 820), (384, 1010), (374, 1190), (450, 1216), (526, 1190), (516, 1010), (502, 820), (492, 640)]), NUIT, 46, plis(450, 600, 1240, 4, 5, .4), ombre=.5)
    for k in (-1, 1): s.piece(forme([(450 + k * 40, 642), (450 + k * 50, 820), (450 + k * 64, 1010), (450 + k * 74, 1188), (450 + k * 83, 1186), (450 + k * 72, 1008), (450 + k * 58, 818), (450 + k * 47, 642)], False), OR_, 5, brillant=.8, ombre=.35)
    for y, r in ((760, 17), (850, 21), (950, 25)):
        s.piece(forme([(450, y - r * 1.7), (450 + r, y), (450, y + r * 1.7), (450 - r, y)], False), CLAIR, 14, brillant=.9, ombre=.3); s.lueur(450, y, r * 1.1, (.35, .75, 1), .55)
    # Ourlet d'or.
    s.piece(forme([(264, 1180), (350, 1206), (450, 1214), (550, 1206), (636, 1180), (638, 1200), (550, 1228), (450, 1236), (350, 1228), (262, 1200)]), OR_, 9, plis(450, 560, 1240, 11, 5, .85), brillant=.6, ombre=.2)
    # Buste.
    s.piece(forme(symetrie([(420, 372), (366, 398), (350, 470), (364, 560), (384, 634)])), BLEU, 70, plis(450, 360, 700, 5, 3, .3))
    s.piece(forme([(424, 396), (450, 410), (476, 396), (490, 520), (482, 636), (450, 646), (418, 636), (410, 520)]), CLAIR, 34, plis(450, 380, 660, 3, 3, .3), ombre=.45)
    # Manches larges : bras gauche le long du corps, bras droit levé vers le bâton.
    s.piece(forme([(362, 404), (322, 440), (292, 560), (262, 690), (246, 770), (300, 800), (352, 782), (360, 690), (376, 560), (388, 450)]), BLEU, 48, plis(330, 400, 820, 6, 6, .5, 1), ombre=.5)
    s.piece(forme([(538, 404), (584, 432), (624, 520), (664, 590), (712, 572), (738, 610), (736, 690), (706, 742), (650, 716), (590, 650), (536, 560), (520, 450)]), BLEU, 48, plis(600, 400, 800, 7, 6, .6, 2), ombre=.5)
    s.piece(forme([(248, 752), (302, 782), (352, 766), (354, 786), (302, 804), (244, 774)]), OR_, 9, brillant=.7, ombre=.2)
    s.piece(forme([(706, 566), (724, 580), (748, 620), (748, 690), (716, 748), (700, 738), (728, 688), (728, 622)]), OR_, 8, brillant=.7, ombre=.2)
    # Mains gantées.
    s.piece(forme([(276, 780), (322, 782), (328, 830), (310, 866), (284, 862), (270, 826)]), CUIR, 22, brillant=.3)
    s.piece(forme([(694, 588), (732, 584), (744, 612), (738, 646), (702, 650), (688, 622)]), CUIR, 20, brillant=.35, ombre=.5)
    for y in (602, 617, 632): s.piece(forme([(696, y - 6), (736, y - 9), (740, y), (736, y + 6), (698, y + 7), (692, y)]), (.27, .16, .10), 7, brillant=.35, ombre=.35)
    # Ceinture.
    anneau(s, 372, 528, 604, 38, CUIR, 12); anneau(s, 372, 528, 602, 7, OR_, 12, ombre=.1); anneau(s, 374, 526, 636, 7, OR_, 12, ombre=.1)
    s.piece(forme([(450, 592), (480, 630), (450, 668), (420, 630)], False), OR_, 16, brillant=.9); s.piece(forme([(450, 610), (466, 630), (450, 650), (434, 630)], False), (.25, .6, .95), 12, brillant=1.2, ombre=.2)
    # Épaulières.
    for k in (-1, 1):
        q = lambda l: [(450 + k * x, y) for x, y in l]
        s.piece(forme(q([(52, 372), (92, 346), (140, 356), (176, 402), (180, 452), (142, 442), (96, 440), (62, 424)])), (.16, .22, .36), 40, brillant=.7)
        s.piece(forme(q([(60, 418), (96, 434), (142, 436), (181, 448), (180, 462), (140, 452), (94, 450), (58, 432)])), OR_, 8, brillant=.9, ombre=.4)
        s.piece(forme(q([(118, 352), (150, 300), (150, 362), (170, 396), (138, 380)])), OR_, 14, brillant=.8, ombre=.4)
    # Capuche : volume, bord doublé, visage dans l'ombre.
    s.piece(forme([(462, 118), (428, 150), (380, 206), (356, 282), (352, 350), (376, 408), (414, 440), (450, 452), (486, 440), (524, 408), (548, 350), (544, 282), (522, 206), (492, 150)]), BLEU, 74, plis(450, 110, 470, 8, 7, .5, .6), ombre=.7)
    s.piece(forme([(452, 184), (416, 218), (390, 280), (386, 344), (412, 398), (450, 418), (488, 398), (514, 344), (510, 280), (486, 218)]), OR_, 12, brillant=.6, ombre=.2)
    s.piece(forme([(452, 196), (421, 226), (398, 283), (394, 342), (418, 391), (450, 409), (482, 391), (506, 342), (502, 283), (480, 226)]), (.012, .016, .03), 40, brillant=0, ombre=0, force=.05, grain=0)
    f = forme([(450, 262), (422, 274), (414, 314), (424, 356), (450, 386), (476, 356), (486, 314), (478, 274)]); s.piece(f * np.clip((yy / S - 292) / 60, 0, 1), (.10, .085, .10), 40, brillant=.02, ombre=0, force=.22)
    for x in (433, 467): s.lueur(x, 313, 4.2, (.55, .92, 1), 2.6); s.lueur(x, 313, 13, (.2, .6, 1), .5)
    # Tête du bâton : griffes d'or et cristal.
    for k in (-1, 1):
        q = lambda l: [(722 + k * x, y) for x, y in l]
        s.piece(forme(q([(4, 288), (30, 262), (46, 214), (36, 160), (14, 128), (28, 168), (32, 212), (18, 248), (0, 268)])), OR_, 9, brillant=.9, ombre=.2)
    anneau(s, 706, 738, 268, 16, OR_, 4)
    c = [(722, 132), (746, 178), (742, 220), (722, 252), (702, 220), (698, 178)]
    s.piece(forme(c, False), (.35, .75, 1.0), 20, brillant=1.5, ombre=0); s.piece(forme([(722, 132), (746, 178), (724, 194)], False), (.75, .95, 1), 20, ombre=0); s.piece(forme([(698, 178), (724, 194), (722, 252), (702, 220)], False), (.16, .45, .8), 20, ombre=0)
    s.lueur(722, 190, 26, (.55, .9, 1), 1.0); s.lueur(722, 190, 78, (.2, .55, 1), .62); s.lueur(690, 330, 150, (.12, .32, .7), .38, True)
    s.fini("joueur")
def pnj():
    s = Scene(); LIN, VERT, BARBE = (.55, .46, .34), (.16, .27, .16), (.50, .24, .10)
    # Homme trapu : jambes courtes, tablier, bras croisés sur le ventre, grande barbe.
    for k in (-1, 1):
        q = lambda l: [(450 + k * x, y) for x, y in l]
        s.piece(forme(q([(14, 930), (150, 930), (152, 1040), (136, 1160), (34, 1160), (18, 1040)])), (.20, .17, .15), 60, plis(450, 900, 1180, 7, 5, .5))
        s.piece(forme(q([(26, 1120), (142, 1116), (148, 1190), (176, 1226), (168, 1248), (26, 1248), (20, 1190)])), CUIR, 40, brillant=.35)
        s.piece(forme(q([(24, 1112), (146, 1108), (152, 1140), (22, 1144)])), (.34, .22, .13), 16, brillant=.2)
    s.piece(forme(symetrie([(390, 470), (292, 500), (252, 620), (246, 790), (268, 940), (330, 1002)])), VERT, 130, plis(450, 460, 1010, 7, 5, .9))
    # Tablier.
    s.piece(forme(symetrie([(392, 560), (352, 640), (324, 800), (312, 960), (322, 1080), (390, 1100)])), LIN, 110, plis(450, 520, 1100, 8, 6, .7), ombre=.5)
    anneau(s, 254, 646, 842, 46, CUIR, 26); s.piece(forme([(414, 850), (486, 850), (490, 908), (410, 908)]), OR_, 14, brillant=.9)
    s.piece(forme([(452, 866), (474, 866), (474, 894), (430, 894), (430, 866)], False), CUIR, 8, ombre=0)
    # Manches retroussées, avant-bras, mains sur les hanches.
    for k in (-1, 1):
        q = lambda l: [(450 + k * x, y) for x, y in l]
        s.piece(forme(q([(118, 484), (186, 494), (238, 560), (268, 660), (272, 728), (206, 742), (176, 664), (140, 590)])), (.62, .56, .46), 48, plis(450, 480, 760, 8, 5, 1))
        s.piece(forme(q([(204, 716), (272, 706), (278, 740), (206, 752)])), (.70, .64, .54), 16)
        s.piece(forme(q([(212, 742), (270, 734), (262, 800), (212, 862), (160, 872), (156, 834), (192, 800)])), PEAU, 30, brillant=.2)
        s.piece(forme(q([(214, 826), (176, 822), (132, 838), (126, 872), (166, 892), (206, 880)])), PEAU, 24, brillant=.2)
    # Gilet ouvert.
    for k in (-1, 1): s.piece(forme([(450 + k * x, y) for x, y in ((70, 462), (152, 486), (190, 580), (194, 720), (178, 836), (132, 842), (126, 700), (112, 570))]), (.17, .10, .07), 26, plis(450, 460, 850, 9, 5, .6), brillant=.2, relief=.45)
    # Tête.
    s.piece(forme(symetrie([(450, 262), (388, 280), (362, 348), (372, 420), (410, 470)])), PEAU, 66, brillant=.2)
    for k in (-1, 1): s.piece(forme([(450 + k * x, y) for x, y in ((84, 352), (108, 340), (112, 382), (92, 408), (82, 392))]), PEAU, 14)
    # Barbe tressée.
    pb = plis(450, 380, 700, 12, 6, .35)
    s.piece(forme([(368, 368), (384, 404), (420, 412), (450, 404), (480, 412), (516, 404), (532, 368), (546, 440), (528, 540), (490, 624), (450, 668), (410, 624), (372, 540), (354, 440)]), BARBE, 54, pb, brillant=.25, grain=.3)
    for k in (-1, 1): s.piece(forme([(450 + k * x, y) for x, y in ((0, 398), (34, 392), (74, 418), (92, 462), (62, 448), (26, 430), (2, 424))]), (.60, .31, .13), 14, pb * .4, brillant=.3, ombre=.5)
    anneau(s, 430, 470, 618, 20, OR_, 4)
    # Visage : nez, sourcils, yeux.
    s.piece(forme([(450, 338), (434, 366), (426, 394), (450, 408), (474, 394), (466, 366)]), (.78, .52, .40), 20, brillant=.35, ombre=.4)
    for k in (-1, 1):
        s.piece(forme([(450 + k * x, y) for x, y in ((16, 346), (48, 340), (50, 358), (18, 362))]), (.05, .04, .04), 9, ombre=0, brillant=.9)
        s.piece(forme([(450 + k * x, y) for x, y in ((8, 336), (40, 316), (70, 330), (44, 332), (12, 350))]), BARBE, 9, ombre=.4)
    # Bonnet de feutre.
    s.piece(forme([(360, 330), (366, 262), (408, 214), (470, 202), (524, 232), (548, 290), (542, 330), (450, 306)]), VERT, 56, plis(450, 200, 340, 6, 3, .5), ombre=.5)
    s.piece(forme([(352, 322), (400, 298), (450, 292), (500, 298), (548, 322), (546, 346), (500, 322), (450, 314), (400, 322), (354, 346)]), (.36, .24, .14), 14, brillant=.2)
    s.lueur(250, 420, 260, (.5, .32, .12), .10, True)
    s.fini("pnj")
def loup():
    """Un loup assis, de face : tient lieu de monture et de mascotte."""
    s = Scene(); POIL, SOMBRE, CLAIRE = (.27, .32, .40), (.13, .16, .22), (.62, .66, .70); m = lambda l: [[(450 + k * x, y) for x, y in l] for k in (-1, 1)]
    # Queue, dos, cuisses.
    s.piece(forme([(610, 1120), (700, 1060), (790, 1080), (820, 1160), (770, 1226), (660, 1236), (590, 1200)]), SOMBRE, 60, plis(700, 1000, 1240, 16, 9, .8), grain=.3)
    for q in m([(60, 760), (190, 800), (262, 920), (280, 1080), (240, 1210), (120, 1236), (60, 1160)]): s.piece(forme(q), SOMBRE, 110, plis(450, 700, 1240, 18, 8, 1), grain=.3)
    for q in m([(128, 1170), (232, 1166), (262, 1210), (250, 1244), (134, 1246), (112, 1214)]): s.piece(forme(q), POIL, 30, grain=.25)
    # Poitrail en touffes, pattes avant.
    s.piece(forme(symetrie([(450, 520), (330, 560), (276, 700), (290, 860), (330, 1010), (390, 1080)])), POIL, 130, plis(450, 500, 1080, 17, 11, .9), grain=.35)
    for q in m([(30, 900), (128, 880), (124, 1040), (112, 1160), (128, 1212), (116, 1246), (30, 1248), (22, 1160)]): s.piece(forme(q), POIL, 44, plis(450, 880, 1240, 14, 4, .4), grain=.3)
    for q in m([(24, 1196), (120, 1192), (134, 1224), (118, 1250), (26, 1252)]): s.piece(forme(q), CLAIRE, 20, grain=.2, ombre=.4)
    s.piece(forme([(450, 610), (530, 640), (566, 720), (530, 760), (548, 830), (500, 850), (496, 930), (450, 1000), (404, 930), (400, 850), (352, 830), (370, 760), (334, 720), (370, 640)]), CLAIRE, 70, plis(450, 560, 1000, 15, 12, .7), grain=.35, ombre=.4)
    # Collier de selle.
    anneau(s, 316, 584, 668, 40, CUIR, 70); anneau(s, 318, 582, 664, 8, OR_, 70, ombre=.1); anneau(s, 322, 578, 704, 8, OR_, 70, ombre=.1)
    s.piece(forme([(450, 716), (486, 764), (450, 816), (414, 764)], False), OR_, 18, brillant=.9); s.piece(forme([(450, 738), (470, 764), (450, 794), (430, 764)], False), (.3, .7, 1), 14, brillant=1.3, ombre=.2); s.lueur(450, 764, 40, (.3, .7, 1), .7)
    # Tête : collerette, oreilles, crâne, joues, museau.
    s.piece(forme(symetrie([(450, 300), (330, 330), (286, 440), (262, 500), (300, 540), (296, 600), (350, 620), (380, 672)])), SOMBRE, 80, plis(450, 280, 690, 20, 10, .9), grain=.35)
    for q in m([(56, 340), (76, 250), (118, 168), (150, 250), (160, 350), (120, 400)]): s.piece(forme(q), POIL, 34, grain=.25)
    for q in m([(82, 340), (96, 270), (118, 214), (134, 280), (138, 340), (112, 372)]): s.piece(forme(q), (.10, .08, .10), 20, ombre=.2)
    s.piece(forme(symetrie([(450, 306), (372, 330), (334, 410), (344, 490), (394, 560), (414, 620)])), POIL, 90, plis(450, 290, 640, 14, 5, .6), grain=.28)
    for q in m([(20, 470), (92, 440), (112, 480), (84, 550), (30, 610), (4, 600)]): s.piece(forme(q), CLAIRE, 34, plis(450, 430, 640, 12, 4, .5), grain=.25, ombre=.25)
    s.piece(forme(symetrie([(450, 420), (418, 450), (402, 540), (404, 600), (426, 634)])), (.46, .50, .56), 44, grain=.2, ombre=.4)
    s.piece(forme([(450, 556), (418, 562), (414, 584), (436, 608), (450, 612), (464, 608), (486, 584), (482, 562)]), (.03, .03, .04), 18, brillant=1.0, ombre=.3)
    for q in m([(28, 448), (58, 428), (78, 434), (62, 456), (36, 462)]): s.piece(forme(q), (.03, .03, .04), 9, ombre=0)
    for x in (398, 502): s.lueur(x, 446, 5, (.6, .95, 1), 2.6); s.lueur(x, 446, 16, (.2, .65, 1), .55)
    s.fini("bete")
if __name__ == "__main__":
    import sys
    from multiprocessing import Process
    ps = [Process(target=f) for f in (mage, pnj, loup)]; [p.start() for p in ps]; [p.join() for p in ps]; sys.exit(max(p.exitcode for p in ps))
