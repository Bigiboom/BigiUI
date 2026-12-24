"""Décors peints -> textures du jeu (BLP2, DXT1, 2048 x 1024, niveaux réduits compris).
Images d'origine : outils/lieux/<nom>.jpg, produites avec Z-Image Turbo (Apache 2.0). Usage : python -B outils/peints.py [noms]"""
import io, pathlib, struct, sys
import numpy as np
from PIL import Image
R = pathlib.Path(__file__).resolve().parent.parent; S, D = R / "outils/lieux", R / "addon/BIGILUA/Decors"
L, H = 2048, 1024
def dxt1(im):
    b = io.BytesIO(); im.save(b, "DDS", pixel_format="DXT1"); q = np.frombuffer(b.getvalue()[128:], "<u2").reshape(-1, 4).copy()
    # Première couleur au plus égale à la seconde : le jeu lit la case 3 du bloc comme un trou noir. Couleurs échangées, ou bloc uni.
    c0, c1, idx = q[:, 0].copy(), q[:, 1].copy(), q[:, 2:].copy()
    assert not ((c0 < c1) & ((idx & 0xAAAA) != 0).any(1)).any(), "bloc à trois couleurs"
    inverse, uni = c0 < c1, c0 == c1
    q[inverse, 0], q[inverse, 1] = c1[inverse], c0[inverse]; q[inverse, 2:] = idx[inverse] ^ 0x5555; q[uni, 2:] = 0
    return q.tobytes()
def blp(im, sortie):
    im = im.convert("RGB").resize((L, H), Image.LANCZOS)
    niveaux, l, h = [], L, H
    while True:
        n = im if (l, h) == (L, H) else im.resize((l, h), Image.LANCZOS)
        if l < 4 or h < 4: n = n.resize((max(4, l), max(4, h))) # un bloc fait 4 x 4 points
        niveaux.append(dxt1(n))
        if l == h == 1: break
        l, h = max(1, l // 2), max(1, h // 2)
    ou, debut = [], 1172
    for n in niveaux: ou.append(debut); debut += len(n)
    vide = [0] * (16 - len(niveaux))
    tete = b"BLP2" + struct.pack("<I4B2I", 1, 2, 0, 0, 1, L, H) + struct.pack("<16I", *ou, *vide) + struct.pack("<16I", *map(len, niveaux), *vide) + bytes(1024)
    assert len(tete) == 1172; sortie.write_bytes(tete + b"".join(niveaux))
if __name__ == "__main__":
    for f in sorted(S.glob("*.jpg")):
        if len(sys.argv) > 1 and f.stem not in sys.argv[1:]: continue
        im = Image.open(f); blp(im, D / (f.stem + ".blp"))
        ecart = np.abs(np.asarray(Image.open(D / (f.stem + ".blp")).convert("RGB"), float) - np.asarray(im.convert("RGB").resize((L, H), Image.LANCZOS), float)).mean()
        print(f.stem, (D / (f.stem + ".blp")).stat().st_size, "écart moyen %.2f" % ecart)
