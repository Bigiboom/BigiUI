# Les plans filmés. Chaque plan : une préparation (hors caméra) puis des étapes (Lua, secondes filmées après).
# Outils Lua : GLISSE(x, y, s) souris (origine en bas à gauche, 1920 x 1080), CLIQUE([bouton]), APPUIE(), RELACHE(), MOLETTE(sens), TOUCHE(k), SUR(cadre[, s]) glisse au centre d'un cadre.
OUTILS = """
TOUCHE = function(k) local b = _G[TOUCHES[k] or ''] if b then b.scripts.OnClick(b) else error('touche ' .. k .. ' non reliée') end end
SUR = function(f, s) local x, y = f:GetCenter() local e = f:GetEffectiveScale() GLISSE(x * e, y * e, s or .5) end
FERME = function(k) _G['BIGILUAFen_' .. k]:Hide() end
"""
COMBAT = """
INCANTES = {} VIE = 5000 GROUPE = { party1 = { 'Kharzog', 4800, 'WARRIOR', vise = true }, party2 = { 'Lunécume', 2900, 'PRIEST' }, party3 = { 'Rokhan', 3600, 'HUNTER' } }
VIES.target = 5000 PLAQUE.w, PLAQUE.h = 110, 30 PLAQUE:SetPoint('CENTER', UIParent, 'CENTER', 140, 150)
EV('GROUP_ROSTER_UPDATE') EV('ACTIONBAR_SLOT_CHANGED') AVANCE(1)
FRAPPE = function(v) VIES.target = v EV('UNIT_HEALTH', 'target') end
SUBIT = function(v) VIE = v EV('UNIT_HEALTH', 'player') end
"""
OPTION = "(function(c, k) for _, p in ipairs(NS.Catalogue()) do if p.cle == c then for _, o in ipairs(p) do if o.cle == k then return o.ligne.c end end end end end)"
ONGLET = "(function(n) for _, f in ipairs(CADRES) do if type(f.t) == 'table' and f.t.texte == n and f.i and f.fond and f:IsVisible() then return f end end end)"
THEME = "(function(n) for _, f in ipairs(CADRES) do if f.theme == n and f:IsVisible() then return f end end end)"
DISPO = "(function(n) for _, f in ipairs(CADRES) do if f.disposition == n and f:IsVisible() then return f end end end)"
PLANS = {
    "reglages": ("", [("", .2), ("NS.Fenetre('themes')", 1), ("SUR(" + THEME + "('encre'), .4)", .5), ("CLIQUE()", .5), ("SUR(" + THEME + "('braise'), .35)", .4), ("CLIQUE()", .5), ("SUR(" + THEME + "('brume'), .35)", .4), ("CLIQUE()", .5),
        ("SUR(" + ONGLET + "('Disposition'), .4)", .5), ("CLIQUE()", .6), ("SUR(" + DISPO + "('classique'), .4)", .5), ("CLIQUE()", .5), ("SUR(" + DISPO + "('soigneur'), .4)", .5), ("CLIQUE()", .5),
        ("SUR(" + ONGLET + "('Joueur et cible'), .4)", .5), ("CLIQUE()", 1), ("SUR(" + OPTION + "('cadres', 'cadrePortraits'), .4)", .6), ("NS.fenetre.cherche:SetText('ta') SUR(NS.fenetre.cherche, .3)", .3), ("NS.fenetre.cherche:SetText('taille')", 1.4)]),
    "touches": ("", [("", .3), ("NS.Fenetre('touches')", 1.2), ("NS.Fenetre('roue')", 1.2)]),
    "personnage": ("", [("", .4), ("TOUCHE('C')", 1.6), ("GLISSE(880, 700, .5)", .8), ("GLISSE(840, 480, .8)", 1), ("GLISSE(1300, 760, .4) EV('PLAYER_EQUIPMENT_CHANGED', 5, false)", 1.2), ("NS.fenetres.perso.segments.Va(3)", 1.4), ("TOUCHE('P9')", 1.3), ("FERME('grimoire')", .6)]),
    "sacs": ("", [("", .3), ("OpenAllBags()", 1.5), ("GLISSE(1500, 470, .5)", .7), ("GLISSE(1720, 470, .7)", .9), ("GLISSE(1560, 330, .5)", .8), ("CloseAllBags()", .6)]),
    "plein_annexes": ("TOTEMS = { { GetTime(), 120, 5 }, { GetTime(), 90, 9 }, { GetTime(), 60, 7 }, { GetTime(), 60, 12 } } ARMES = { 1700, 40 } VOL, HUMEUR = 'vol', 1 GROUPE = GROUPE or {} GROUPE.pet = { 'Croc', 4200, 'HUNTER' } if BIGILUAUnite_pet then BIGILUAUnite_pet:Show() end", [("", .3), ("EV('PLAYER_TOTEM_UPDATE') EV('PLAYER_CONTROL_LOST') EV('UNIT_PET')", 2.2)]),
    "plein_alchimie": ("PROFS_TEST = 171", [("", .3), ("METIER = 3 EV('TRADE_SKILL_SHOW')", 3)]),
    "plein_verrou": ("", [("", .3), ("TOUCHE('N')", 1.7), ("SUR((function() for _, f in ipairs(CADRES) do if type(f.n) == 'table' and f.verrou and f.shown and not f.n.isAvailable and f.px > 1000 then return f end end end)(), .4)", 1.5)]),
    "plein_objet": ("", [("", .3), ("TOUCHE('C')", 1.2), ("OpenAllBags()", 1), ("GLISSE(1500, 640, .4)", 1.5)]),
    "talents": ("", [("", .3), ("TOUCHE('N')", 1.7), ("SUR((function() for _, f in ipairs(CADRES) do if type(f.n) == 'table' and f.n.ID == 5 then return f end end end)(), .6)", .7), ("CLIQUE()", .6), ("CLIQUE()", .6), ("CLIQUE()", .9), ("GLISSE(640, 480, .4)", 1.7), ("GLISSE(700, 210, .4)", 1.7), ("FERME('talents')", .5)]),
    "grimoire": ("", [("", .3), ("TOUCHE('P9')", 1), ("SUR(NS.fenetres.grimoire.familles.rangs[3], .4)", .5), ("CLIQUE()", 1.3), ("GLISSE(900, 700, .5)", .8), ("GLISSE(1300, 520, .6)", .9), ("FERME('grimoire')", .5)]),
    "suivi": ("", [("", 1.4), ("AVANCEES[1] = 1 EV('QUEST_LOG_UPDATE')", 1.1), ("AVANCEES[1] = 2 EV('QUEST_LOG_UPDATE')", 1), ("AVANCEES[4] = 3 EV('QUEST_LOG_UPDATE')", 1), ("AVANCEES[1] = 3 FINIES[1] = true EV('QUEST_LOG_UPDATE')", 1.4), ("SUIVI_ORDRE = { 4, 2 } VISEE = 4 EV('QUEST_TURNED_IN', 1)", 1.2), ("SUIVI_ORDRE = { 4, 2, 5 } EV('QUEST_WATCH_LIST_CHANGED', 5, true)", 1.3)]),
    "journal": ("", [("", .3), ("TOUCHE('L')", 1.7), ("SUR(NS.fenetres.journal.liste.rangs[2], .5)", .7), ("CLIQUE()", 1.6), ("GLISSE(760, 560, .5)", .7), ("FERME('journal')", .5)]),
    "marchand": ("PNJ = 'Aubergiste Kauth'", [("", .3), ("OpenAllBags() EV('MERCHANT_SHOW')", 1.7), ("SUR(NS.fenetres.marchand.liste.rangs[2], .4)", .7), ("SUR(NS.fenetres.marchand.liste.rangs[5], .5)", .7), ("CLIQUE()", 1.2), ("FERME('marchand') CloseAllBags()", .6)]),
    "butin": ("", [("", .3), ("EV('LOOT_OPENED', false)", 1.4), ("SUR(NS.fenetres.butin.liste.rangs[2], .4)", .6), ("CLIQUE()", 1), ("SUR(NS.fenetres.butin.liste.rangs[1], .3)", .4), ("CLIQUE()", 1.1)]),
    "combat": (COMBAT, [("", .3), ("CIBLE, COMBAT = true, true EV('PLAYER_REGEN_DISABLED') EV('PLAYER_TARGET_CHANGED') EV('NAME_PLATE_UNIT_ADDED', 'target') INCANTES.player = 'Éclair de givre' EV('UNIT_SPELLCAST_START', 'player')", 1.1), ("CLIC(BIGILUALame1 or BIGILUAEmplacement1, true) FRAPPE(3600)", .7), ("INCANTES.target = 'Hurlement' EV('UNIT_SPELLCAST_START', 'target') SUBIT(3400)", .6), ("FROID[2] = true EV('ACTIONBAR_UPDATE_COOLDOWN') FRAPPE(1900)", .8), ("SUBIT(1500)", 1), ("INCANTES = {} EV('UNIT_SPELLCAST_STOP', 'player') EV('UNIT_SPELLCAST_STOP', 'target') FRAPPE(250)", .9), ("SUBIT(3900) CIBLE = false COMBAT = false EV('NAME_PLATE_UNIT_REMOVED', 'target') EV('PLAYER_REGEN_ENABLED') EV('PLAYER_TARGET_CHANGED')", .9)]),
    "niveau": ("", [("", .3), ("XP = 88000 EV('PLAYER_XP_UPDATE', 'player')", 1.2), ("NIVEAU, XP = 58, 2000 EV('PLAYER_LEVEL_UP', 58, 40, 60, 0, 0, 1, 1, 1, 1, 1) EV('PLAYER_XP_UPDATE', 'player')", 4)]),
    "lieu": ("", [("", .3), ("ZONE, SOUSZONE = 'Les Tarides', 'La Croisée' EV('ZONE_CHANGED_NEW_AREA')", 4.2)]),
    "courrier": ("", [("", .3), ("EV('MAIL_SHOW')", 1.3), ("SUR(NS.fenetres.courrier.liste.rangs[1], .4)", .5), ("CLIQUE()", 1.4), ("SUR(NS.fenetres.courrier.tout, .5)", .6), ("CLIQUE()", 1.6), ("NS.fenetres.courrier.segments.Va(2) NS.fenetres.courrier.a:SetText('Lunécume') NS.fenetres.courrier.suj:SetText('Merci') NS.fenetres.courrier.mot:SetText('Bien reçu. À dimanche.') JOINTES[1], JOINTES[2] = { 30, 1, 3 }, { 22, 5, 2 } EV('MAIL_SEND_INFO_UPDATE')", 1.2), ("SUR(NS.fenetres.courrier.envoyer, .4)", .5), ("CLIQUE()", 1.3), ("FERME('courrier') CloseAllBags()", .5)]),
    "banque": ("PNJ = 'Banquière Ondine'", [("", .3), ("EV('BANKFRAME_OPENED')", 2), ("GLISSE(760, 660, .5)", .6), ("GLISSE(930, 600, .5)", .6), ("FERME('banque') CloseAllBags()", .6)]),
    "metiers": ("", [("", .3), ("NS.fenetres.metiers.temoin:Show()", 1.6), ("SUR(NS.fenetres.metiers.cartes[1], .5)", .5), ("METIER = 1 EV('TRADE_SKILL_SHOW')", 1.7), ("SUR(NS.fenetres.metiers.liste.rangs[7], .4)", .4), ("CLIQUE()", 1.4), ("SUR(NS.fenetres.metiers.faire, .5)", .6), ("CLIQUE() INCANTE, DUREE = INCANTE or 'Couture', 1400 EV('TRADE_SKILL_CRAFT_BEGIN', 1)", 1.25), ("EV('TRADE_SKILL_ITEM_CRAFTED_RESULT', { itemID = 707, quantity = 1 })", 1.8), ("FERME('metiers')", .5)]),
    "social": ("", [("", .3), ("NS.Bascule('social', 1)", 1.7), ("SUR(NS.fenetres.social.liste.rangs[2], .5)", .5), ("CLIQUE()", 1.3), ("NS.fenetres.social.segments.Va(2) EV('CHAT_MSG_GUILD', 'Quelqu’un pour Stratholme ?', 'Silène', '', '', '', '', 0, 0, '', 0, 1, 'g13') EV('CHAT_MSG_GUILD', 'Je prends mes potions et j’arrive.', 'Marchevent', '', '', '', '', 0, 0, '', 0, 2, 'g11')", 2.2), ("GLISSE(1000, 940, .5)", .8), ("FERME('social')", .5)]),
    "messages": ("", [("", .3), ("CHUCHOTE('Marchevent', 'Tu viens à Stratholme ? Il nous manque un mage.')", 1.6), ("SUR(NS.Messages.fenetres[1].e, .5)", .5), ("NS.Messages.fenetres[1].e:SetFocus() NS.Messages.fenetres[1].e:SetText('J’arrive dans deux minutes.')", .7), ("NS.Messages.fenetres[1].e.scripts.OnEnterPressed(NS.Messages.fenetres[1].e)", .9), ("CHUCHOTE('Marchevent', 'Parfait, on t’attend devant la porte.')", 1.1), ("CHUCHOTE('Lunécume', 'J’ai tes potions !')", .9), ("SUR(NS.Messages.fenetres[1].onglets[2], .4)", .4), ("CLIQUE()", 1.1), ("SOURIS = { 900, 560 } NS.Messages.Detache(NS.Messages.fenetres[1], 2)", 1.2), ("NS.Bascule('social', 6)", 1.9), ("FERME('social') for _, w in ipairs(NS.Messages.fenetres) do w.Ferme() end", .6)]),
    "groupes": ("", [("", .3), ("NS.fenetres.groupes.temoin:Show()", 1.5), ("SUR(NS.fenetres.groupes.roles[1], .5)", .3), ("CLIQUE()", .7), ("SUR(NS.fenetres.groupes.acts.rangs[3], .4)", .3), ("CLIQUE()", .4), ("SUR(NS.fenetres.groupes.lancer, .4)", .3), ("CLIQUE()", .8), ("TROUVES = true EV('LFG_LIST_SEARCH_RESULTS_RECEIVED')", 1.6), ("SUR(NS.fenetres.groupes.liste.rangs[2], .5)", .8), ("FERME('groupes')", .5)]),
    "collections": ("", [("", .3), ("NS.fenetres.collections.temoin:Show()", 2.2), ("SUR(NS.fenetres.collections.liste.rangs[4], .5)", .4), ("CLIQUE()", 1.7), ("NS.fenetres.collections.segments.Va(3)", 1.7), ("FERME('collections')", .5)]),
    "etats": (COMBAT, [("", .3), ("CIBLE, COMBAT = true, true EV('PLAYER_REGEN_DISABLED') EV('PLAYER_TARGET_CHANGED') INCANTES.player = 'Éclair de givre' EV('UNIT_SPELLCAST_START', 'player') SOUFFLE('BREATH', 42000, 60000, 'Souffle') EV('PLAYER_SWING', 2.6, 0) EV('PLAYER_SWING', 1.8, 1) CONTROLES[1] = { 'Étourdi', 9 } EV('LOSS_OF_CONTROL_ADDED', 'player', 1)", 1.4)]),
    "tirages": (COMBAT, [("", .3), ("CIBLE = true EV('PLAYER_TARGET_CHANGED') TIRE(1, { 30, 'Gants du loup des plaines', 1, 3 }) TIRE(2, { 45, 'Bâton du serment oublié', 1, 4, besoin = false }) TIRE(3, { 51, 'Fourrure intacte', 3, 2 })", 1.6)]),
    "veille": ("", [("", .3), ("ABSENT = true EV('PLAYER_FLAGS_CHANGED', 'player')", 3)]),
    "vols": ("", [("", .3), ("TaxiFrame:Show() EV('TAXIMAP_OPENED', 1)", 1.4), ("GLISSE(850, 700, .3)", .8)]),
    "pause": ("", [("", .3), ("GameMenuFrame:Show()", 2.2), ("GLISSE(260, 730, .5)", .4), ("GLISSE(250, 600, .5)", .4), ("GLISSE(230, 420, .6)", .8), ("FERME('pause')", .6)]),
}
# Cas durs, hors de la vidéo : tout plein ou tout vide. Chaque écran ouvert, montré, refermé.
DURS = {
    "sacs": "OpenAllBags()", "banque": "PNJ = 'Banquière Ondine' EV('BANKFRAME_OPENED')", "metiers": "METIER = 1 EV('TRADE_SKILL_SHOW')", "social": "NS.Bascule('social', 2)",
    "groupes": "NS.fenetres.groupes.temoin:Show() TROUVES = true EV('LFG_LIST_SEARCH_RESULTS_RECEIVED')", "collections": "NS.fenetres.collections.temoin:Show()", "marchand": "PNJ = 'Aubergiste Kauth' OpenAllBags() EV('MERCHANT_SHOW')", "courrier": "EV('MAIL_SHOW')", "journal": "TOUCHE('L')",
}
for _n, _o in DURS.items():
    for _e in ("PLEIN", "VIDE"): PLANS[_e.lower() + "_" + _n] = (_e + "()", [("", .1), (_o, 2.2)] + ([("SUR(NS.fenetres.%s.liste.rangs[6], .3)" % _n, .4), ("CLIQUE()", 1.5)] if _e == "PLEIN" and _n in ("metiers", "collections", "marchand", "courrier", "journal", "social") else []))
# Mode manette : plans à part.
import scenarios_manette
MOCK = scenarios_manette.MOCK
PLANS.update(scenarios_manette.plans(COMBAT)); PLANS.update(scenarios_manette.poses())
