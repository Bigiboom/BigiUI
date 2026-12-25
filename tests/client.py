# Simulateur du client, partagé avec film.py.
import sys, re, os, pathlib
P = pathlib.Path(__file__).resolve().parents[1]
BT = P.parent / "BigiTools"
PYLUA = os.environ.get("BIGILUA_PYLUA") or str(BT / "engine/tests/lua51/pylua")
DOC = os.environ.get("BIGILUA_DOC") or str(BT / "ref/wow-ui-forever/Interface/AddOns/Blizzard_APIDocumentationGenerated")
sys.path[:0] = [PYLUA, str(P / "tests")]
from lupa import lua51
import dessin
NOMS = {"SetOwner", "SetAction", "AddMessage", "SetQuestItem", "SetUnit", "AddLine", "SetMinimumWidth", "SetShapeshift", "SetPetAction", "SetSpellBookItem", "SetInventoryItem", "SetLootItem", "SetMerchantItem", "SetBuybackItem", "SetTrainerService", "SetQuestLogItem", "SetSpellByID", "SetFacing", "SetInboxItem", "SetSendMailItem", "SetBagItem", "SetItemByID", "Insert"}
LIAISONS = """
local b = { "1","2","3","4","5","6","A","E","R","F","BUTTON5","BUTTON4" } for i, k in ipairs(b) do LIAISONS["ACTIONBUTTON" .. i] = k end
b = { "SHIFT-SPACE","CTRL-SPACE","SHIFT-A","SHIFT-E","SHIFT-R","G","W","SHIFT-1","SHIFT-2","SHIFT-3","SHIFT-4","V" } for i, k in ipairs(b) do LIAISONS["MULTIACTIONBAR1BUTTON" .. i] = k end
b = { "X","SHIFT-F","SHIFT-BUTTON4","SHIFT-BUTTON5","SHIFT-S" } for i, k in ipairs(b) do LIAISONS["MULTIACTIONBAR2BUTTON" .. i] = k end
for s = 1, 12 do ACTIONS[s] = { "spell", 100 + s } end for s = 61, 72 do ACTIONS[s] = { "spell", s } end for s = 49, 60 do ACTIONS[s] = { "item", s } end
for c, k in pairs({ TOGGLECHARACTER0 = "C", TOGGLESPELLBOOK = "P9", TOGGLETALENTS = "N", TOGGLEQUESTLOG = "L", OPENALLBAGS = "B" }) do LIAISONS[c] = k end
"""
def monte(film=False, avant=""):
    """Un client neuf avec l'addon chargé, personnage connecté."""
    rt = lua51.LuaRuntime(encoding="utf-8", unpack_returned_tuples=True)
    noms = set(NOMS)
    for f in pathlib.Path(DOC).glob("*.lua"): noms |= set(re.findall(r'Name = "(\w+)",\s*\n\s*Type = "Function"', f.read_text(encoding="utf-8", errors="replace")))
    g = rt.globals(); g.METHODES = rt.table_from({n: True for n in noms}); g.MESURE = dessin.mesure
    for n in ("simule", "simule_compteur", "simule_carte", "simule_fenetres", "simule_ecrans", "simule_messages", "simule_pratique", "charge"): rt.execute((P / f"tests/{n}.lua").read_text(encoding="utf-8"))
    rt.execute(LIAISONS + avant + "\nBIGILUA_DB = { vu = true, version = 99 } NS = {}\n" + os.environ.get("BIGILUA_REGLAGES", ""))
    for f in (dessin.ADDON / "BIGILUA.toc").read_text(encoding="utf-8").splitlines():
        if f.strip().endswith(".lua") and not f.startswith("Guides\\"): rt.eval("function(s, n) assert(loadstring(s, n))('BIGILUA', NS) end")((dessin.ADDON / f.strip()).read_text(encoding="utf-8"), "@" + f.strip())
    rt.execute("SOURIS = { 960, 620 } EV('PLAYER_LOGIN') EV('PLAYER_ENTERING_WORLD') EV('UPDATE_BINDINGS') AVANCE(6) if BIGILUAFenetre then BIGILUAFenetre:Hide() end AVANCE(8)")
    if film: rt.execute("FILM = true\n" + (P / "tests/infobulle.lua").read_text(encoding="utf-8"))
    return rt
