# Usage : python -B outils/icones.py <dossier de SVG Lucide>. Rend chaque icône en blanc, 64 x 64, dans Images. Demande resvg_py.
import sys, pathlib, io, resvg_py
from PIL import Image
D = pathlib.Path(__file__).resolve().parents[1] / "addon/BIGILUA/Images"
for f in sorted(pathlib.Path(sys.argv[1]).glob("*.svg")):
    b = resvg_py.svg_to_bytes(svg_string=f.read_text(encoding="utf-8").replace("currentColor", "#ffffff"), width=256, height=256)
    m = Image.open(io.BytesIO(bytes(b))).convert("RGBA").getchannel("A").resize((64, 64), Image.LANCZOS)
    im = Image.new("RGBA", (64, 64), (255, 255, 255, 0)); im.putalpha(m); im.save(D / (f.stem + ".tga")); print(f.stem, m.getextrema())
