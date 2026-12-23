# Usage : python -B tests/film.py <plan|tout> <dossier> [échelle=0.6667] [--reel]. Filme l'addon dans le faux client, à 30 images par seconde (60 avec BIGILUA_IPS=60).
# Sort <plan>.mp4 et <plan>-planche.png (8 instants). Décor flouté par défaut (publiable) ; --reel : le décor net.
import sys, os, time, pathlib, subprocess, shutil, multiprocessing as mp
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
IPS = int(os.environ.get("BIGILUA_IPS", "30")) # 30 ou 60
def rend(a):
    import dessin
    liste, e, public, souris, clic = a
    return dessin.dessine(liste, e, 0, public, souris, clic).tobytes()
def filme(nom):
    # Une erreur Lua ne traverse pas les processus : on la renvoie en texte, sinon le parent attend sans fin.
    try: return joue(nom)
    except Exception as x: raise RuntimeError(str(x)[:1500]) from None
def joue(nom):
    """Joue le plan dans le faux client et rend chaque image sous forme de liste."""
    import client, dessin, scenarios
    avant, etapes = scenarios.PLANS[nom]
    rt = client.monte(avant=scenarios.MOCK if nom.startswith('manette') else ''); g = rt.globals(); rendu, avance = g.RENDU, g.AVANCE
    rt.execute(scenarios.OUTILS + avant); rt.execute((client.P / "tests/infobulle.lua").read_text(encoding="utf-8")); rt.execute("CLICVU = -9 FILM = true for _, f in ipairs(CADRES) do f.survol = nil end")
    images = []
    def capte(s):
        for _ in range(max(1, round(s * IPS))):
            avance(1 / IPS)
            c = (g.T - g.CLICVU) / .35
            images.append(([dessin.aplatis(o) for o in rendu().values()], (g.SOURIS[1], g.SOURIS[2]), c if 0 <= c < 1 else None))
    g.AVANCEFILM = capte
    for code, s in etapes: rt.execute(code); capte(s)
    j = [l for l in rt.eval("table.concat(BIGILUA_DB.journal, '\\n')").splitlines() if "ERREUR" in l]
    return images, j
def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]; public = "--reel" not in sys.argv
    import scenarios
    noms = [n for n in scenarios.PLANS if "_" not in n] if args[0] == "tout" else args[0].split(","); D = pathlib.Path(args[1]); D.mkdir(parents=True, exist_ok=True); e = float(args[2]) if len(args) > 2 else .6667
    L, H = round(1920 * e), round(1080 * e)
    vrai = pathlib.Path.home() / "scoop/apps/ffmpeg/current/bin/ffmpeg.exe"; ff = str(vrai) if vrai.exists() else shutil.which("ffmpeg")
    rate = 0
    from PIL import Image
    with mp.Pool(10) as bain:
        plans = [(n, bain.apply_async(filme, (n,))) for n in noms]
        for n, p in plans:
            t = time.time()
            try: images, j = p.get()
            except Exception as x: print("KO", n, ":", x); rate += 1; continue
            for l in j: print("   ", n, l)
            # yuv420p : dimensions paires.
            v = subprocess.Popen([ff, "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % (L, H), "-r", str(IPS), "-i", "-", "-vf", "crop=trunc(iw/2)*2:trunc(ih/2)*2", "-c:v", "libx264", "-preset", "medium", "-crf", "17", "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(D / (n + ".mp4"))], stdin=subprocess.PIPE)
            choix = {round(i * (len(images) - 1) / 7) for i in range(8)}; vues = []
            for i, b in enumerate(bain.imap(rend, ((l, e, public, s, c) for l, s, c in images), chunksize=2)):
                v.stdin.write(b)
                if i in choix: vues.append(Image.frombytes("RGB", (L, H), b).resize((960, 540), Image.LANCZOS))
            v.stdin.close(); rate += v.wait() != 0
            k = Image.new("RGB", (1920, 540 * ((len(vues) + 1) // 2)))
            for i, x in enumerate(vues): k.paste(x, (i % 2 * 960, i // 2 * 540))
            k.save(D / (n + "-planche.png"))
            print("ok", n, "%.1f s filmées, %.0f s de rendu" % (len(images) / IPS, time.time() - t), flush=True)
    sys.exit(1 if rate else 0)
if __name__ == "__main__": main()
