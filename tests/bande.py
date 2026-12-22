# Usage : python -B tests/bande.py <sortie.png> plan départ pas_ms nombre [x0,y0,x1,y1] [largeur]. Une animation image par image, de gauche à droite puis de haut en bas, avec l'instant écrit.
import sys, pathlib, multiprocessing as mp
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import film
def vue(x): return film.rend(x)
def main(o, nom, t0, pas, n, zone="0,0,1920,1080", larg="640"):
    from PIL import Image, ImageDraw, ImageFont
    images, j = film.filme(nom); print(nom, *j)
    z = tuple(map(int, zone.split(","))); W = int(larg); H = round(W * (z[3] - z[1]) / (z[2] - z[0])); n = int(n); c = 4 if n > 9 else 3
    ts = [float(t0) + k * float(pas) / 1000 for k in range(n)]
    with mp.Pool(4) as b: r = b.map(vue, [(l, 1, True, s, q) for l, s, q in (images[min(len(images) - 1, round(t * film.IPS))] for t in ts)])
    p = Image.new("RGB", (c * (W + 6), ((n + c - 1) // c) * (H + 6)), "white"); f = ImageFont.load_default(22)
    for k, x in enumerate(r):
        v = Image.frombytes("RGB", (1920, 1080), x).crop(z).resize((W, H), 1); d = ImageDraw.Draw(v); d.rectangle((0, 0, 96, 28), fill="black"); d.text((6, 2), "%d ms" % round(k * float(pas)), fill="white", font=f)
        p.paste(v, (k % c * (W + 6), k // c * (H + 6)))
    p.save(o)
if __name__ == "__main__": main(*sys.argv[1:])
