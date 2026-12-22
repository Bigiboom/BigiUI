# Chaque méthode et fonction C_* appelée par BIGILUA doit exister dans la doc officielle de Forever.
import re, sys, pathlib
P = pathlib.Path(__file__).resolve().parents[1]
DOC = pathlib.Path(sys.argv[1])
noms, enums, events = set(), set(), set()
for f in DOC.glob("*.lua"):
    s = f.read_text(encoding="utf-8", errors="replace")
    ns = re.search(r'Namespace = "(\w+)"', s)
    for n in re.findall(r'Name = "(\w+)",\s*\n\s*Type = "Function"', s):
        noms.add(n)
        if ns: noms.add(ns.group(1) + "." + n)
    enums |= set(re.findall(r'Name = "(\w+)"', s))
    events |= set(re.findall(r'LiteralName = "(\w+)"', s))
code = "\n".join(f.read_text(encoding="utf-8") for f in (P / "addon/BIGILUA").glob("*.lua"))
code = re.sub(r"--[^\n]*", "", code).replace("AB.", "C_ActionBar.")
LUA = {"match", "find", "gsub", "format", "upper", "lower", "sub"}
CLIENT = set("SetFrameRef WrapScript GetFrameRef CallMethod ChildUpdate Posture".split())
miss = sorted({m for m in re.findall(r":(\w+)\(", code) if m not in noms | LUA | CLIENT})
missc = sorted({m for m in re.findall(r"\b(C_\w+\.\w+)", code) if m not in noms})
misse = sorted({m for m in re.findall(r"Enum\.\w+\.(\w+)", code) if m not in enums})
missev = sorted({m for m in re.findall(r'"([A-Z]+(?:_[A-Z]+)+)"', code) if m not in events})
print("méthodes :", miss, "\nC_ :", missc, "\nEnum :", misse, "\névénements à vérifier :", missev)
