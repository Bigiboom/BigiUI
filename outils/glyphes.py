# Icônes au trait de la carte, du compteur et du lanceur, sur une grille de 24, traits ronds de 2 : python outils/glyphes.py
import pathlib
from PIL import Image, ImageDraw
D = pathlib.Path(__file__).resolve().parents[1] / "addon/BIGILUA/Images"; N, K = 48, 4; E = N * K / 24
def glyphe(nom, *formes):
    m = Image.new("L", (N * K, N * K)); d = ImageDraw.Draw(m); w = round(2 * E)
    def trait(p):
        q = [(x * E, y * E) for x, y in p]; d.line(q, fill=255, width=w, joint="curve")
        for x, y in q: d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=255)
    for f in formes:
        if f[0] == "rond": _, x, y, r = f; d.ellipse(((x - r) * E - w / 2, (y - r) * E - w / 2, (x + r) * E + w / 2, (y + r) * E + w / 2), outline=255, width=w)
        elif f[0] == "disque": _, x, y, r = f; d.ellipse(((x - r) * E, (y - r) * E, (x + r) * E, (y + r) * E), fill=255)
        elif f[0] == "arc": _, x, y, r, a, b = f; d.arc(((x - r) * E - w / 2, (y - r) * E - w / 2, (x + r) * E + w / 2, (y + r) * E + w / 2), a, b, fill=255, width=w)
        elif f[0] == "plein": d.polygon([(x * E, y * E) for x, y in f[1]], fill=255); trait(f[1] + f[1][:1])
        else: trait(f)
    im = Image.new("RGBA", m.size, (255, 255, 255, 0)); im.putalpha(m); im.resize((N, N), Image.LANCZOS).save(D / (nom + ".tga"))
glyphe("mappe", [(3, 6), (9, 3), (15, 6), (21, 3), (21, 18), (15, 21), (9, 18), (3, 21), (3, 6)], [(9, 3), (9, 18)], [(15, 6), (15, 21)])
glyphe("barres", [(4, 20), (4, 13)], [(10, 20), (10, 4)], [(16, 20), (16, 9)], [(21, 20), (21, 15)])
glyphe("bulle", [(21, 15), (21, 5), (3, 5), (3, 21), (7, 17), (19, 17), (21, 15)])
glyphe("epingle", [(12, 22), (6, 15.5), (4.6, 12), (5, 7.6), (8, 3.6), (12, 2.4), (16, 3.6), (19, 7.6), (19.4, 12), (18, 15.5), (12, 22)], ("rond", 12, 10, 2.6))
glyphe("viseur", ("rond", 12, 12, 7), [(12, 1.5), (12, 5)], [(12, 19), (12, 22.5)], [(1.5, 12), (5, 12)], [(19, 12), (22.5, 12)], ("disque", 12, 12, 2))
glyphe("ouvre", [(15, 3), (21, 3), (21, 9)], [(21, 3), (14, 10)], [(9, 21), (3, 21), (3, 15)], [(3, 21), (10, 14)])
glyphe("reduit", [(14, 4), (14, 10), (20, 10)], [(14, 10), (21, 3)], [(4, 14), (10, 14), (10, 20)], [(10, 14), (3, 21)])
glyphe("grille", ("disque", 6, 6, 2.6), ("disque", 18, 6, 2.6), ("disque", 6, 18, 2.6), ("disque", 18, 18, 2.6), ("disque", 12, 12, 2.6))
glyphe("cap", ("plein", [(12, 2.5), (19.5, 21), (12, 16.6), (4.5, 21)]))
glyphe("grotte", [(2.5, 20.5), (7, 9), (12, 3.5), (17.5, 8.5), (21.5, 20.5), (2.5, 20.5)], ("arc", 12, 20, 4.4, 180, 360))
glyphe("bateau", [(3, 15), (21, 15), (18, 20.5), (6, 20.5), (3, 15)], [(12, 15), (12, 3), (18.5, 11.5), (12, 11.5)])
glyphe("crane", ("arc", 12, 11, 8, 145, 395), [(5.4, 15.4), (8, 17), (8, 21), (16, 21), (16, 17), (18.6, 15.4)], ("disque", 9, 12, 1.7), ("disque", 15, 12, 1.7))
glyphe("retour", [(9, 14), (4, 9), (9, 4)], [(4, 9), (15, 9), (19, 11), (20.5, 15), (19, 19), (15, 20.5), (11, 20.5)])
glyphe("porte", [(5, 21), (5, 9), (8, 4.5), (12, 3), (16, 4.5), (19, 9), (19, 21)], [(2.5, 21), (21.5, 21)], [(12, 3), (12, 21)])
glyphe("oeil", [(2, 12), (6, 7), (12, 5), (18, 7), (22, 12), (18, 17), (12, 19), (6, 17), (2, 12)], ("rond", 12, 12, 3))
glyphe("porte_voix", [(3, 10), (3, 14), (7, 14), (17, 20), (17, 4), (7, 10), (3, 10)], ("arc", 17, 12, 4, 300, 60))
glyphe("gomme", [(4, 7), (20, 7)], [(9, 7), (9, 4), (15, 4), (15, 7)], [(6, 7), (7, 21), (17, 21), (18, 7)])
