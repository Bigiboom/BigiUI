# Les plans filmés en mode manette, ajoutés à ceux de scenarios.py. Préfixe manette_ ; pour 60 images par seconde : BIGILUA_IPS=60.
# TAPE(k) appuie et relâche un bouton, PAD(k, bas) le tient, STICK(x, y) incline le stick droit.
import pathlib
MOCK = "".join((pathlib.Path(__file__).parent / (n + ".lua")).read_text(encoding="utf-8") + "\n" for n in ("simule_manette",))
AVANT = "SOURIS = { -90, 700 } BRANCHE() AVANCE(3) "
TAPEFILM = "TAPE = function(k, s) PAD(k, true) AVANCEFILM(s or .07) PAD(k, false) end "
def plan(avant, etapes): return (AVANT + avant + TAPEFILM, etapes)
def T(k, s=.3): return ("TAPE('%s')" % k, s)
def P(k, bas, s=.3): return ("PAD('%s', %s)" % (k, "true" if bas else "false"), s)
def plans(COMBAT):
    debut = "CIBLE, COMBAT = true, true EV('PLAYER_REGEN_DISABLED') EV('PLAYER_TARGET_CHANGED') EV('NAME_PLATE_UNIT_ADDED', 'target') INCANTES.player = 'Éclair de givre' EV('UNIT_SPELLCAST_START', 'player') "
    froid = "FROID[%d] = true EV('SPELL_UPDATE_COOLDOWN') "
    proc = "NS.Signale(C_Spell.GetSpellName(%s), %s) "
    return {
        "manette_croix": plan(COMBAT, [("", .7), (debut, .7), ("TAPE('PADDUP') FRAPPE(4100)", .35), ("TAPE('PADDRIGHT') FRAPPE(3300) " + froid % 183, .4), P("PADLTRIGGER", 1, .45), ("TAPE('PAD3') FRAPPE(2700) " + froid % 193, .3), ("TAPE('PADDUP') SUBIT(3400) " + froid % 190, .4), P("PADLTRIGGER", 0, .3), P("PADRTRIGGER", 1, .4), (proc % ("select(2, GetActionInfo(202))", "true"), .6), ("TAPE('PAD4') FRAPPE(1500)", .25), (proc % ("select(2, GetActionInfo(202))", "false") + froid % 202, .35), P("PADLTRIGGER", 1, .5), ("TAPE('PAD1') FRAPPE(700) " + froid % 212, .5), ("PAD('PADLTRIGGER', false) PAD('PADRTRIGGER', false)", .5), ("TAPE('PADDLEFT') FRAPPE(200)", .5), ("SUBIT(4600) INCANTES = {} CIBLE = false COMBAT = false EV('UNIT_SPELLCAST_STOP', 'player') EV('NAME_PLATE_UNIT_REMOVED', 'target') EV('PLAYER_REGEN_ENABLED') EV('PLAYER_TARGET_CHANGED')", 1.4)]),
        "manette_fenetres": plan("", [("", .3), ("OpenAllBags()", 1.1), T("PADDRIGHT", .2), T("PADDRIGHT", .2), T("PADDDOWN", .2), T("PADDDOWN", .3), T("PADDLEFT", .5), T("PAD2", .5), ("BIGILUAMenu_user:Click()", 1.3), T("PADDDOWN", .18), T("PADDDOWN", .18), T("PADDDOWN", .35), T("PADDRIGHT", .4), T("PADRSHOULDER", .9), T("PADRSHOULDER", 1), T("PAD2", .5), ("BIGILUAMenu_bookopen:Click()", 1.2), T("PADDRIGHT", .25), P("PADDDOWN", 1, .8), P("PADDDOWN", 0, .4), T("PAD2", .5)]),
        "manette_roue": plan("", [("", .5), P("PADPADDLE1", 1, .5), ("STICK(.6, -.75)", .4), ("STICK(-.6, -.75)", .4), ("STICK(.05, .98)", .6), ("PAD('PADPADDLE1', false)", .7), ("STICK(.7, .7)", .3), ("STICK(.98, .1)", .3), ("local a = BIGILUARoue.attrs for i = 1, a.compte do if (a['c' .. i] or ''):find('_user') then STICK(a['x' .. i] / a.rayon, a['y' .. i] / a.rayon) end end", .8), ("PAD('PADPADDLE1', true)", .2), ("PAD('PADPADDLE1', false) STICK(0, 0)", 1.4), T("PADDDOWN", .3), T("PADDDOWN", .3), T("PAD2", .5),
            ("PNJ = 'Capitaine Sorine' Q = { titre = 'Les traces du loup', recit = 'La meute approche des fermes. Suivez les traces au nord, avant la neige.', objectif = 'Rapporter 8 crocs au capitaine.', choix = 3, objets = 1, xp = 1450, or_ = 2350, cout = 0, requis = 0 } EV('QUEST_COMPLETE')", 1.6), T("PADDRIGHT", .4), T("PADDRIGHT", .4), T("PAD1", 1), T("PAD1", .9)]),
    }
# Captures fixes, hors bande-annonce.
def poses():
    q = "PNJ = 'Capitaine Sorine' Q = { titre = 'Les traces du loup', recit = 'La meute approche des fermes. Suivez les traces au nord, avant la neige.', objectif = 'Rapporter 8 crocs au capitaine.', choix = 0, objets = 1, xp = 1450, or_ = 2350, cout = 0, requis = 0 } "
    return {"manette_p_quete": plan(q, [("EV('QUEST_DETAIL')", 2)]), **{"manette_p_" + n: plan("", [("", .1), (o, 2)] + s) for n, o, s in (
        ("marchand", "PNJ = 'Aubergiste Kauth' OpenAllBags() EV('MERCHANT_SHOW')", []), ("talents", "BIGILUAMenu_sparkles:Click()", [T("PADDRIGHT", .5)]), ("courrier", "EV('MAIL_SHOW')", [T("PADDDOWN", .5)]), ("social", "NS.Bascule('social', 1)", [T("PADDDOWN", .5)]),
        ("groupes", "BIGILUAMenu_castle:Click()", []), ("collections", "BIGILUAMenu_pawprint:Click()", [T("PADDDOWN", .5)]), ("pause", "GameMenuFrame:Show()", [T("PADDDOWN", .5)]), ("reglages", "NS.Fenetre('manette')", [T("PADDRIGHT", .5)]), ("carte", "BIGILUAMenu_mappe:Click()", []), ("banque", "PNJ = 'Ondine' EV('BANKFRAME_OPENED')", []),
        ("messages", "CHUCHOTE('Marchevent', 'Tu viens à Stratholme ?')", []), ("outils", "BIGILUAPadOutils:Click()", [T("PADDDOWN", .5)]), ("pose", "BIGILUAMenu_bookopen:Click()", [T("PADDRIGHT", .3), ("TAPE('PAD4')", .8), P("PADLTRIGGER", 1, .5)]))}}
