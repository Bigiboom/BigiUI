# Usage : python -B tests/photo.py <dossier> plan:seconde … Rend des instants précis d'un film en taille réelle (1920 × 1080).
import sys, pathlib, multiprocessing as mp
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import film
def photo(a):
    nom, ts, d = a
    from PIL import Image
    images, j = film.filme(nom)
    for t in ts:
        l, s, c = images[min(len(images) - 1, round(t * film.IPS))]
        Image.frombytes("RGB", (1920, 1080), film.rend((l, 1, True, s, c))).save(pathlib.Path(d) / ("%s-%s.png" % (nom, t)))
    return nom + "".join("\n   " + x[:300] for x in j)
if __name__ == "__main__":
    d, v = sys.argv[1], {}; pathlib.Path(d).mkdir(parents=True, exist_ok=True)
    for x in sys.argv[2:]: n, t = x.split(":"); v.setdefault(n, []).append(float(t))
    with mp.Pool(8) as b:
        for n in b.imap_unordered(photo, [(n, t, d) for n, t in v.items()]): print("ok", n)
