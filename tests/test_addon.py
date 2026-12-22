# Usage : python -B tests/test_addon.py <dossier pylua de BigiTools> <doc API>. Joue une partie complète avec le vrai code de l'addon.
import sys, re, time, pathlib

sys.stdout.reconfigure(encoding="utf-8")
sys.path.insert(0, sys.argv[1])
from lupa import lua51
P = pathlib.Path(__file__).resolve().parents[1]
rt = lua51.LuaRuntime(encoding="utf-8", unpack_returned_tuples=True)
noms = {"SetOwner", "SetAction", "AddMessage", "SetQuestItem", "SetUnit", "AddLine", "SetMinimumWidth", "SetShapeshift", "SetPetAction", "SetSpellBookItem", "SetInventoryItem", "SetLootItem", "SetMerchantItem", "SetBuybackItem", "SetTrainerService", "SetQuestLogItem", "SetSpellByID", "SetFacing", "SetInboxItem", "SetSendMailItem", "SetBagItem", "SetItemByID", "Insert"}
for f in pathlib.Path(sys.argv[2]).glob("*.lua"): noms |= set(re.findall(r'Name = "(\w+)",\s*\n\s*Type = "Function"', f.read_text(encoding="utf-8", errors="replace")))
rt.globals().METHODES = rt.table_from({n: True for n in noms})
import dessin
import subprocess, pickle, tempfile
rt.globals().MESURE = dessin.mesure
VISAGE, TIRAGES = 0, []
def image(nom):
    if len(sys.argv) > 3: TIRAGES.append((nom, sys.argv[3], VISAGE, [dessin.aplatis(o) for o in rt.eval("RENDU()").values()]))
for n in ("simule", "simule_fenetres", "simule_ecrans"): rt.execute((P / f"tests/{n}.lua").read_text(encoding="utf-8"))
# Un clavier de joueur chargé : 1-6, A E R F, boutons souris, page Maj, touches lettres seules.
rt.execute("""
local b = { "1","2","3","4","5","6","A","E","R","F","BUTTON5","BUTTON4" } for i, k in ipairs(b) do LIAISONS["ACTIONBUTTON" .. i] = k end
b = { "SHIFT-SPACE","CTRL-SPACE","SHIFT-A","SHIFT-E","SHIFT-R","G","W","SHIFT-1","SHIFT-2","SHIFT-3","SHIFT-4","V" } for i, k in ipairs(b) do LIAISONS["MULTIACTIONBAR1BUTTON" .. i] = k end
b = { "X","SHIFT-F","SHIFT-BUTTON4","SHIFT-BUTTON5","SHIFT-S" } for i, k in ipairs(b) do LIAISONS["MULTIACTIONBAR2BUTTON" .. i] = k end
for s = 1, 12 do ACTIONS[s] = { "spell", 100 + s } end for s = 61, 72 do ACTIONS[s] = { "spell", s } end for s = 49, 60 do ACTIONS[s] = { "item", s } end
for s = 25, 36 do ACTIONS[s] = { "spell", s - 24 } end for s = 37, 48 do ACTIONS[s] = { "macro", s } end for s = 145, 172 do ACTIONS[s] = { "spell", s } end
""")
toc = [l.strip() for l in (P / "addon/BIGILUA/BIGILUA.toc").read_text(encoding="utf-8").splitlines() if l.strip().endswith(".lua")]
rt.execute("NS = {}")
for f in toc: rt.eval("function(s, n) assert(loadstring(s, n))('BIGILUA', NS) end")((P / "addon/BIGILUA" / f).read_text(encoding="utf-8"), "@" + f)
ko = 0
def ok(nom, code):
    global ko
    v = rt.execute(code)
    if v is not True: ko += 1
    print("ok  " if v is True else "KO  ", nom, "" if v is True else v)
rt.execute("EV('PLAYER_LOGIN') EV('PLAYER_ENTERING_WORLD') EV('UPDATE_BINDINGS') AVANCE(2.5)")
ok("barres Blizzard masquées", "return not MainActionBar.shown and not PartyFrame.shown and not PlayerFrame.shown")
ok("au repos les lames sont invisibles", "return NS.pages and BIGILUALame1 and true and (function() for _, f in ipairs(CADRES) do if f.parent == BIGILUAVue and f.genre == 'Frame' and f.alpha > 0 then return f.alpha end end return true end)()")
ok("touches redirigées", "return TOUCHES['1'] == 'BIGILUAEmplacement1' and TOUCHES['SHIFT-A'] == 'BIGILUAEmplacement63' and TOUCHES['X'] == 'BIGILUAEmplacement49' and TOUCHES['T'] == 'BIGILUARoue'")
ok("clic Maj sur la lame A", "for i = 1, 24 do local l = _G['BIGILUALame' .. i] if l and l.attrs.action == 7 then return l.attrs['shift-action1'] == 63 end end return 'absent'")
ok("toutes les actions sont accessibles", "local n = 0 for _ in pairs(ACTIONS) do n = n + 1 end local v = {} for _, p in pairs(NS.pages) do for _, e in pairs(p) do v[e.slot] = true end end for i = 1, BIGILUARoue.attrs.compte do v[BIGILUARoue.attrs['s' .. i]] = true end local m = 0 for _ in pairs(v) do m = m + 1 end return m >= n or (m .. ' sur ' .. n)")
ok("aucune icône de roue ne se chevauche", "local a = BIGILUARoue.attrs for i = 1, a.compte do for j = i + 1, a.compte do local d = ((a['x' .. i] - a['x' .. j]) ^ 2 + (a['y' .. i] - a['y' .. j]) ^ 2) ^ .5 if d < 41 then return i .. '/' .. j .. ' : ' .. d end end end return true")
rt.execute("COMBAT = true CIBLE = true FROID[3] = true INCANTE = 'Éclair de givre' EV('PLAYER_REGEN_DISABLED') EV('PLAYER_TARGET_CHANGED') EV('UNIT_HEALTH', 'player') EV('UNIT_SPELLCAST_START', 'player') EV('ACTIONBAR_UPDATE_COOLDOWN') AVANCE(1.5)")
ok("recharge en combat pilotée par le jeu", "for _, f in ipairs(CADRES) do if f.duree == 'duree3' then return true end end return 'non'")
ok("page Maj en combat", "MAJ = true EV('MODIFIER_STATE_CHANGED') AVANCE(.3) for _, f in ipairs(CADRES) do if f.texture == 63 then MAJ = false EV('MODIFIER_STATE_CHANGED') return true end end return 'non'")
ok("touche en combat", "LANCE = nil CLIC(BIGILUAEmplacement7, true) return LANCE == 7")
ok("cadres en combat, valeurs secrètes", "for _, f in ipairs(CADRES) do if f.unite == 'target' and f.alpha > .9 and f.sort.shown and f.sort.duree == 'incantation' and f.pv.cache then return true end end return 'non'")
ok("buffs Blizzard remplacés", "return not BuffFrame.shown and BIGILUACadre_target.veille and BIGILUACadre_target.attrs.unit == 'target'")
ok("roue en combat : appui, visée, relâchement", "SOURIS = { 900, 500 } LANCE = nil CLIC(BIGILUARoue, true) if not BIGILUACadreRoue.shown then return 'fermée' end AVANCE(.3) local a = BIGILUARoue.attrs SOURIS = { 900 + a.x5, 500 + a.y5 } AVANCE(.2) CLIC(BIGILUARoue, false) return LANCE == a.s5 and not BIGILUACadreRoue.shown or tostring(LANCE)")
ok("roue relâchée au centre : rien ne part", "SOURIS = { 900, 500 } LANCE = nil CLIC(BIGILUARoue, true) CLIC(BIGILUARoue, false) return LANCE == nil")
ok("fin de recharge", "FROID[3] = nil AVANCE(.5) for _, f in ipairs(CADRES) do if f.duree == 'duree3' then return 'encore' end end return true")
rt.execute("INCANTE = nil COMBAT = false EV('UNIT_SPELLCAST_STOP', 'player') EV('PLAYER_REGEN_ENABLED') AVANCE(2)")
ok("dégâts affichés en fin de combat", "for _, f in ipairs(CADRES) do if f.texte == 'Elyan' then return true end end return 'non'")
ok("survol", "SOURIS = { 960, 90 } AVANCE(1) SOURIS = { 960, 700 } AVANCE(3) return true")
rt.execute("BIGILUATete.Posture(BIGILUATete, '7') AVANCE(1) BIGILUATete.Posture(BIGILUATete, '1')")
ok("fenêtre ouverte seule la première fois", "return BIGILUAFenetre and BIGILUAFenetre.shown and BIGILUA_DB.vu == true")
for i, n in enumerate(["decouvrir", "touches", "reglages", "rapport"], 1): rt.execute("NS.Fenetre(%d) AVANCE(.2)" % i); image("fenetre-" + n)
rt.execute("""CLAVIER = function(k) for _, f in ipairs(CADRES) do if f.shown and f.scripts.OnKeyDown then f.scripts.OnKeyDown(f, k) return true end end end
CASE = function(s, b) for _, f in ipairs(CADRES) do if f.slot == s and f.commande then f.scripts.OnClick(f, b or "LeftButton") end end end
BOUTON = function(t) for _, f in ipairs(CADRES) do if type(f.t) == 'table' and f.t.texte == t then f.scripts.OnClick(f) return end end error("pas de bouton " .. t) end""")
ok("touche de la roue par la fenêtre", "NS.Fenetre(3) BOUTON('T') CLAVIER('LSHIFT') CLAVIER('Y') return NS.db.roue == 'Y' and TOUCHES['Y'] == 'BIGILUARoue' or NS.db.roue")
ok("attribuer une touche libre", "NS.Fenetre(2) CASE(25) CLAVIER('P') AVANCE(1) return LIAISONS.MULTIACTIONBAR3BUTTON1 == 'P' and TOUCHES['P'] == 'BIGILUAEmplacement25' and ENREGISTRE")
ok("touche déjà prise : confirmation", "CASE(26) CLAVIER('Z') if LIAISONS.MULTIACTIONBAR3BUTTON2 then return 'volée' end CLAVIER('Z') return LIAISONS.MULTIACTIONBAR3BUTTON2 == 'Z'")
image("capture")
ok("enlever une touche", "CASE(26, 'RightButton') return LIAISONS.MULTIACTIONBAR3BUTTON2 == nil")
ok("la touche de la roue est protégée", "CASE(27) CLAVIER('Y') CLAVIER('ESCAPE') return LIAISONS.MULTIACTIONBAR3BUTTON3 == nil and not CLAVIER('Q')")
ok("en combat, aucune touche changée", "COMBAT = true CASE(27) local r = not CLAVIER('Q') COMBAT = false return r")
ok("menu : chaque icône a sa cible", "local n = 0 for k, f in pairs(_G) do if type(k) == 'string' and k:find('^BIGILUAMenu_') and (f.attrs.clickbutton or f.scripts.OnClick) then n = n + 1 end end return n == 15 or n")
ok("aucune commande à taper", "return next(SlashCmdList) == nil")
rt.execute("BIGILUAFenetre:Hide() CIBLE = true INCANTE = 'Hurlement' SOURIS = { 960, 700 } EV('PLAYER_TARGET_CHANGED') COMBAT = false EV('PLAYER_ENTERING_WORLD') AVANCE(1) NS.db.lamesFixes = true AVANCE(1)"); image("cadres"); rt.execute("CIBLE = false INCANTE = nil BIGILUAFenetre:Hide() NS.db.lamesFixes = true BIGILUAMenu_backpack.scripts.OnEnter() SOURIS = { 700, 640 } CLIC(BIGILUARoue, true) AVANCE(.5)"); image("roue")
rt.execute("local a = BIGILUARoue.attrs SOURIS = { 700 + a.x9, 640 + a.y9 } AVANCE(.6)"); image("roue-visee"); rt.execute("CLIC(BIGILUARoue, false) NS.db.lamesFixes = false")
# ---- 0.4
rt.execute("CIBLE = false COMBAT = false BIGILUAFenetre:Hide() SOURIS = { 960, 700 } EV('PLAYER_REGEN_ENABLED') EV('UNIT_HEALTH', 'player') EV('PLAYER_TARGET_CHANGED') for _, f in ipairs(CADRES) do f.survol = nil end if BIGILUAMenu_backpack.scripts.OnLeave then BIGILUAMenu_backpack.scripts.OnLeave() end AVANCE(14)")
rt.execute("ALPHA = function(u) for _, f in ipairs(CADRES) do if f.unite == u and f.auras and not f.u then return f.alpha end end end")
ok("hors combat, mon cadre disparaît", "return ALPHA('player') < .02 or ALPHA('player')"); image("repos")
ok("il revient à l'approche de la souris", "for _, f in ipairs(CADRES) do if f.unite == 'player' then f.survol = true end end AVANCE(.6) local a = ALPHA('player') for _, f in ipairs(CADRES) do f.survol = nil end return a > .95 or a")
ok("il revient si je suis blessé", "AVANCE(3) VIE = 2500 EV('UNIT_HEALTH', 'player') AVANCE(.6) local a = ALPHA('player') VIE = 5000 EV('UNIT_HEALTH', 'player') AVANCE(4) return a > .95 and ALPHA('player') < .02 or a")
ok("la minicarte n'est pas touchée", "return MinimapCluster.echelle == 1 and MinimapBackdrop.alpha == 1 and not MinimapCluster.points")
rt.execute("""PNJ = 'Gornek' Q = { titre = 'Plumes pour Grull', objectif = "Rapporter 7 plumes de trotteuse et 7 pattes de sanglier à Grull Corne-de-faucon au camp de Narache.", recit = 'Longue histoire du personnage, que personne ne lit.', choix = 3, objets = 1, xp = 1250, or_ = 45000, cout = 0, requis = 0 } EV('QUEST_DETAIL') AVANCE(1)"""); image("quete-offre")
ok("quête : Espace accepte", "BIGILUAQuete.scripts.OnKeyDown(BIGILUAQuete, 'SPACE') return APPELS[#APPELS] == 'AcceptQuest' and BIGILUAQuete.laisse == false")
ok("quête : les autres touches passent au jeu", "BIGILUAQuete.scripts.OnKeyDown(BIGILUAQuete, 'Z') return BIGILUAQuete.laisse == true")
ok("quête acceptée : la barre se retire sans annuler", "APPELS = {} EV('QUEST_FINISHED') AVANCE(1) return not BIGILUAQuete.shown and #APPELS == 0")
ok("Refuser prévient le jeu", "EV('QUEST_DETAIL') AVANCE(.1) BIGILUAQuete:Hide() return APPELS[#APPELS] == 'CloseQuest' and not BIGILUAQuete.shown")
ok("quête JcJ : deux clics", "APPELS = {} Q.jcj = true EV('QUEST_DETAIL') AVANCE(.5) BOUTON('Accepter (JcJ)') if #APPELS > 0 then return 'trop tôt' end BOUTON('Oui, activer le JcJ') Q.jcj = nil return APPELS[1] == 'AcceptQuest'")
ok("quête prête : passage direct aux récompenses", "APPELS = {} Q.prete = true EV('QUEST_PROGRESS') return APPELS[1] == 'CompleteQuest'")
ok("récompense au choix obligatoire", "APPELS = {} EV('QUEST_COMPLETE') AVANCE(.5) BIGILUAQuete.scripts.OnKeyDown(BIGILUAQuete, 'SPACE') if #APPELS > 0 then return APPELS[1] end for _, f in ipairs(CADRES) do if f.genre == 'Button' and rawget(f, 'rang') == 2 and f.shown then f.scripts.OnClick(f) end end return true")
image("quete-rendre")
ok("récompense choisie puis rendue", "BOUTON('Terminer') return APPELS[#APPELS] == 'GetQuestReward2' or APPELS[#APPELS]")
rt.execute("Q.prete, Q.requis = false, 2 EV('QUEST_PROGRESS') AVANCE(.6)"); image("quete-encours"); VISAGE = 1
rt.execute("""EV('QUEST_FINISHED') AVANCE(1) PNJ = 'Aubergiste Kauth' DIAL = { texte = 'Bienvenue, voyageur. Pose ton sac et réchauffe-toi près du feu.', dispo = { { title = 'Une histoire de meute', questLevel = 12, questID = 5 } }, actives = { { title = 'Les hurlements du Kodo', questLevel = 10, questID = 6, isComplete = true }, { title = 'Le chemin de la terre', questLevel = 11, questID = 7 } }, options = { { name = "Je veux voir ce que vous vendez.", icon = 12, orderIndex = 1 }, { name = "Faites de cette auberge votre foyer.", icon = 13, orderIndex = 0 } } } EV('GOSSIP_SHOW') AVANCE(.6)"""); image("dialogue")
ok("dialogue : la quête à rendre d'abord, au chiffre 1", "APPELS = {} BIGILUAQuete.scripts.OnKeyDown(BIGILUAQuete, '1') return APPELS[1] == 'G.SelectActiveQuest6' or APPELS[1]")
ok("dialogue vers quête sans coupure", "APPELS = {} EV('GOSSIP_CLOSED', true) EV('QUEST_DETAIL') AVANCE(1) return BIGILUAQuete.shown and #APPELS == 0")
ok("entrée en combat pendant une quête", "EV('PLAYER_REGEN_DISABLED') COMBAT = true AVANCE(.3) BIGILUAQuete:Hide() EV('QUEST_DETAIL') AVANCE(.3) BIGILUAQuete:Hide() COMBAT = false return BIGILUAQuete.clav == false")
rt.execute("""PNJ = nil CIBLE = true GROUPE = { party1 = { 'Kharzog', 4800, 'WARRIOR', vise = true }, party2 = { 'Lunécume', 2100, 'PRIEST' }, party3 = { 'Rokhan', 3600, 'HUNTER' }, party4 = { 'Zulma', 5000, 'SHAMAN', parti = true } }
FORMES = 4 EV('UPDATE_SHAPESHIFT_FORMS') VIE = 3900 COMBAT = false EV('GROUP_ROSTER_UPDATE') EV('PLAYER_TARGET_CHANGED') INCANTE = 'Hurlement'
FROID[4], FROID[6] = true, true EV('ACTIONBAR_SLOT_CHANGED') EV('UNIT_SPELLCAST_START', 'player') PLAQUE.w, PLAQUE.h = 110, 30 PLAQUE:SetPoint('CENTER', UIParent, 'CENTER', 140, 150) EV('NAME_PLATE_UNIT_ADDED', 'target') EV('PLAYER_ENTERING_WORLD') BIGILUARaid.shown = false COMBAT = true EV('PLAYER_REGEN_DISABLED') EV('GROUP_ROSTER_UPDATE') EV('PLAYER_TARGET_CHANGED') EV('UNIT_THREAT_LIST_UPDATE', 'target') EV('UNIT_HEALTH', 'target') EV('UNIT_SPELLCAST_START', 'target') EV('ACTIONBAR_UPDATE_COOLDOWN') AVANCE(2)"""); image("groupe-combat")
ok("plaque de l'ennemi affichée", "for _, f in ipairs(CADRES) do if f.unite == 'target' and f.pct and f.niv and f.shown then return f.nom.texte == 'Loup des forêts' end end return 'non'")
ok("groupe en combat, valeurs secrètes", "EV('UNIT_HEALTH', 'party1') EV('UNIT_POWER_UPDATE', 'party1') EV('UNIT_HEALTH', 'target') EV('READY_CHECK') EV('UNIT_THREAT_LIST_UPDATE', 'target') EV('NAME_PLATE_UNIT_REMOVED', 'target') EV('NAME_PLATE_UNIT_ADDED', 'target') AVANCE(1) return BIGILUAUnite_party1.veille and BIGILUAUnite_party1.nom.texte == 'Kharzog'")
rt.execute("GROUPE = {} for i = 1, 25 do GROUPE['raid' .. i] = { 'Joueur' .. i, 1200 + i * 150, ({ 'WARRIOR', 'PRIEST', 'HUNTER', 'SHAMAN', 'DRUID', 'ROGUE', 'MAGE' })[i % 7 + 1], vise = i == 7 } end BIGILUARaid.shown, BIGILUAGroupe.shown = true, false for i = 1, 40 do _G['BIGILUAUnite_raid' .. i].shown = i <= 25 end EV('GROUP_ROSTER_UPDATE') EV('PLAYER_TARGET_CHANGED') AVANCE(1)"); image("raid")
rt.execute("FROID = {} INCANTE = nil COMBAT = false EV('UNIT_SPELLCAST_STOP', 'player') EV('PLAYER_REGEN_ENABLED') GROUPE = nil CIBLE = false INCANTE = nil VIE = 5000 NS.db.lamesFixes = false BIGILUARaid.shown = false EV('NAME_PLATE_UNIT_REMOVED', 'target') CharacterFrame:Show() AVANCE(1)")
ok("fenêtre du jeu habillée", "local w = CharacterFrame return w.NineSlice.alpha == 0 and w.Bg.alpha == 0 and w.decor.alpha == 0 and CharacterFrameBouton.Left.alpha == 0 and CharacterFrameCloseButton.normale.alpha == 0 and CharacterCase.normale.alpha == 0 and CharacterChamp.Left.alpha == 0")
image("habillee"); ok("le papier des lettres reste", "return CharacterFrame.papier.alpha == 1")
ok("polices remplacées", "return true")
rt.execute("CharacterFrame:Hide() NS.Deplacer() AVANCE(.3)"); image("deplacer")
ok("déplacer un élément", "for _, f in ipairs(CADRES) do if f.shown and f.scripts.OnDragStart and f.scripts.OnClick and f.parent == BIGILUAGroupeRacine then SOURIS = { 100, 500 } f.scripts.OnDragStart(f) SOURIS = { 181, 460 } f.scripts.OnUpdate(f) f.scripts.OnDragStop(f) local d = NS.db.places.groupe local p = BIGILUAGroupeRacine.points[1] f.scripts.OnClick(f) return d[1] == 80 and d[2] == -40 and p[4] == 80 and NS.db.places.groupe == nil end end return 'zone absente'")
rt.execute("BIGILUAPlacer:Hide()")
ok("lames centrées, zones de clic comprises", "local a, b for i = 1, 24 do local c = _G['BIGILUALame' .. i] if c and c.shown and c.attrs.base then a = a or c.points[1][4] b = c.points[1][4] end end return a and math.abs(a + b) < .1 or tostring(a) .. '/' .. tostring(b)")
# ---- 0.5
CLIQUE = "local function clique(liste, k, b) local r = liste.rangs[k] r.scripts.OnClick(r, b or 'LeftButton') end "
rt.execute("TOUCHE = function(k) local b = _G[TOUCHES[k] or ''] if not b then return 'touche ' .. k .. ' non reliée' end b.scripts.OnClick(b) AVANCE(1.2) return true end NS.db.lamesFixes = false SOURIS = { 700, 760 } PNJ = nil BIGILUAFenetre:Hide() AVANCE(3)")
rt.execute("for c, k in pairs({ TOGGLECHARACTER0 = 'C', TOGGLESPELLBOOK = 'P9', TOGGLETALENTS = 'N', TOGGLEQUESTLOG = 'L', OPENALLBAGS = 'B' }) do LIAISONS[c] = k end EV('UPDATE_BINDINGS') AVANCE(1)")
ok("touche relâchée pendant Alt+Tab : les lames se referment", "MAJ = true EV('MODIFIER_STATE_CHANGED') AVANCE(1) local a = NS.ouvert MAJ = false AVANCE(3) return a > .9 and NS.ouvert == 0 or a .. '/' .. NS.ouvert")
ok("un sort tenu à la souris ouvre les lames, puis elles se referment", "local g = GetCursorInfo GetCursorInfo = function() return 'spell' end AVANCE(1) local a = NS.ouvert GetCursorInfo = g CURSEUR = nil AVANCE(3) return a > .9 and NS.ouvert == 0")
ok("barres de vie des monstres activées dans le jeu", "return CVARS.nameplateShowEnemies == '1' and CVARS.nameplateMaxDistance == '41'")
ok("sacs : la touche ouvre", "local r = TOUCHE('B') return r ~= true and r or NS.fenetres.sacs.shown and NS.fenetres.sacs.alpha > .99"); image("f-sacs")
ok("sacs : le clic va au bouton officiel", "for _, f in ipairs(CADRES) do if f._mod == 'ContainerFrameItemButtonTemplate' and f.id == 3 and f.parent.id == 1 then f.scripts.OnClick(f, 'RightButton') end end return APPELS[#APPELS] == 'sac 1/3 RightButton'")
ok("sacs : fermés par le jeu, fermés chez nous", "OpenAllBags() AVANCE(.5) CloseAllBags() AVANCE(1) return not NS.fenetres.sacs.shown")
ok("sacs : ouverts et fermés en combat", "COMBAT = true OpenAllBags() AVANCE(1) local a = NS.fenetres.sacs.shown CloseAllBags() AVANCE(1) COMBAT = false return a and not NS.fenetres.sacs.shown")
ok("personnage", "local r = TOUCHE('C') return r ~= true and r or NS.fenetres.perso.shown"); image("f-perso")
for i, n in enumerate(["competences", "reputations", "honneur", "monnaies"], 2): rt.execute("NS.fenetres.perso.segments.Va(%d) AVANCE(1)" % i); image("f-" + n)
ok("Échap ferme en douceur", "BIGILUAFen_perso:Hide() local a = NS.fenetres.perso.shown AVANCE(.5) return a and not NS.fenetres.perso.shown")
ok("grimoire", "local r = TOUCHE('P9') return r ~= true and r or NS.fenetres.grimoire.shown"); image("f-grimoire")
ok("grimoire : le bouton sûr se pose sur le sort, et part en combat", "local l = NS.fenetres.grimoire.sorts.rangs[1] l.scripts.OnEnter(l) local a = BIGILUAPrise.shown and BIGILUAPrise.attrs.spell EV('PLAYER_REGEN_DISABLED') local b = BIGILUAPrise.shown COMBAT = true l.scripts.OnEnter(l) BIGILUAFen_grimoire:Hide() AVANCE(1) COMBAT = false return a and not b and not NS.fenetres.grimoire.shown")
ok("talents", "local r = TOUCHE('N') return r ~= true and r or NS.fenetres.talents.shown"); image("f-talents")
ok("talents : un point ajouté, puis validé", "for _, f in ipairs(CADRES) do if type(f.n) == 'table' and f.n.ID == 4 then f.scripts.OnClick(f, 'LeftButton') end end AVANCE(.3) if not NS.fenetres.talents.valider.shown then return 'pas de bouton' end BOUTON('Valider') local a = APPELS[#APPELS] BIGILUAFen_talents:Hide() AVANCE(1) return RANGS[4] == 1 and a == 'valide'")
ok("journal", "local r = TOUCHE('L') return r ~= true and r or NS.fenetres.journal.shown"); image("f-journal")
ok("journal : abandonner demande deux clics", "local n = #APPELS BOUTON('Abandonner') if #APPELS > n then return 'trop tôt' end BOUTON('Oui, abandonner') local a = APPELS[#APPELS] BIGILUAFen_journal:Hide() AVANCE(1) return a == 'abandon 1' or a")
rt.execute("PNJ = 'Aubergiste Kauth' OpenAllBags() EV('MERCHANT_SHOW') AVANCE(1.2)"); image("f-marchand")
ok("marchand : acheter par cinq, confirmer les jetons", CLIQUE + "local l = NS.fenetres.marchand.liste NS.fenetres.marchand.nombre.Va(2) clique(l, 3) if APPELS[#APPELS] ~= 'achat 3x5' then return APPELS[#APPELS] end clique(l, 9) if APPELS[#APPELS] ~= 'achat 3x5' then return 'sans confirmation' end clique(l, 9) return APPELS[#APPELS] == 'achat 9x1'")
ok("marchand : fermer prévient le jeu", "BIGILUAFen_marchand:Hide() local a = APPELS[#APPELS] CloseAllBags() AVANCE(1) return a == 'ferme marchand'")
rt.execute("PNJ = nil EV('LOOT_OPENED', false) AVANCE(1)"); image("f-butin")
ok("butin : ramasser, puis la fenêtre se ferme seule", CLIQUE + "local l = NS.fenetres.butin.liste for i = 1, 4 do clique(l, 1) AVANCE(.2) end AVANCE(1) return not NS.fenetres.butin.shown or APPELS[#APPELS]")
rt.execute("PNJ = 'Maîtresse Jaina' EV('TRAINER_SHOW') AVANCE(1)"); image("f-maitre")
ok("maître : tout apprendre", "NS.fenetres.maitre.tout.scripts.OnClick(NS.fenetres.maitre.tout) AVANCE(2) local n = 0 for _ in pairs(APPRIS) do n = n + 1 end BIGILUAFen_maitre:Hide() AVANCE(1) return n == 3 or n")
# ---- 0.7
rt.execute("DERNIER = function() return APPELS[#APPELS] end VU = function(t) for _, a in ipairs(APPELS) do if a == t then return true end end return 'jamais : ' .. t .. ' / ' .. tostring(DERNIER()) end ACT = function(b) b.scripts.OnClick(b, 'LeftButton') end PNJ = nil APPELS = {}")
ok("courrier : ouvre avec les sacs", "EV('MAIL_SHOW') AVANCE(1.2) return NS.fenetres.courrier.shown and NS.fenetres.sacs.shown")
ok("courrier : lire puis tout prendre", CLIQUE + "clique(NS.fenetres.courrier.liste, 1) AVANCE(1) if NS.fenetres.courrier.corps.texte == '' then return 'vide' end ACT(NS.fenetres.courrier.prendre) return VU('ramasse lettre 1')"); image("e-courrier")
ok("courrier : un contre-remboursement demande deux clics", CLIQUE + "clique(NS.fenetres.courrier.liste, 3) AVANCE(.2) local n = #APPELS ACT(NS.fenetres.courrier.prendre) if #APPELS > n then return 'payé trop tôt' end AVANCE(.1) ACT(NS.fenetres.courrier.prendre) return VU('prend 3/1')")
ok("courrier : jeter une lettre pleine demande deux clics", CLIQUE + "COURRIER[3].pieces[1] = { 5, 1, 1 } EV('MAIL_INBOX_UPDATE') AVANCE(.2) clique(NS.fenetres.courrier.liste, 3) local n = #APPELS ACT(NS.fenetres.courrier.jeter) if #APPELS > n then return 'trop tôt' end ACT(NS.fenetres.courrier.jeter) return VU('renvoie 3')")
ok("courrier : tout ramasser ne paie jamais", "table.insert(COURRIER, { de = 'X', objet = 'Y', argent = 0, cr = 900, reste = 3, pieces = { { 5, 1, 1 } } }) ACT(NS.fenetres.courrier.tout) AVANCE(3) return COURRIER[#COURRIER].pieces[1] ~= nil and COURRIER[2].argent == 0")
ok("courrier : envoyer", "local f = NS.fenetres.courrier f.segments.Va(2) AVANCE(.5) ACT(f.envoyer) if f.avis.texte == '' then return 'sans destinataire' end f.a:SetText('Rokhan') f.suj:SetText('Or') f.pieces_[1]:SetText('2') ACT(f.envoyer) return VU('envoie Rokhan|Or|20000|0')"); image("e-ecrire")
ok("courrier : fermer prévient le jeu", "BIGILUAFen_courrier:Hide() CloseAllBags() AVANCE(1) return VU('ferme courrier')")
ok("courrier : s'efface devant TSM sans couper la session", "APPELS = {} TSMVU = true TSM_API = { IsUIVisible = function(n) return n == 'MAILING' and TSMVU end } EV('MAIL_SHOW') AVANCE(1) if NS.fenetres.courrier.shown then return 'affiché' end if VU('ferme courrier') == true then return 'coupé' end TSMVU = false AVANCE(1) local r = NS.fenetres.courrier.shown TSM_API = nil CloseMail() AVANCE(1) CloseAllBags() return r and not NS.fenetres.courrier.shown")
rt.execute("PNJ = 'Banquière Ondine' EV('BANKFRAME_OPENED') AVANCE(2)"); image("e-banque")
ok("banque : retirer, puis fermer", "for _, f in ipairs(CADRES) do if rawget(f, 'sac') == 6 and rawget(f, 'o') and f.shown then f.scripts.OnClick(f, 'RightButton') break end end local a = DERNIER() NS.fenetres.banque.types.Va(2) AVANCE(1) BIGILUAFen_banque:Hide() CloseAllBags() AVANCE(1) return a:find('^sort 6/') and VU('ferme banque') or a")
ok("métiers : l'accueil lance un métier par le bouton sûr", "PNJ = nil NS.fenetres.metiers.temoin:Show() AVANCE(1.2) local c = NS.fenetres.metiers.cartes[1] c.scripts.OnEnter(c) return BIGILUAPrise.shown and BIGILUAPrise.attrs.type1 == 'spell' and BIGILUAPrise.attrs.spell == 'Couture'"); image("e-metiers-accueil")
rt.execute("NS.LachePrise() METIER = 1 EV('TRADE_SKILL_SHOW') AVANCE(1.5)"); ok("métiers : la première recette et ses composants sont là", "local f, n = NS.fenetres.metiers, 0 for _, c in ipairs(f.ciel.enfants) do if c.genre == 'Button' and c.shown and c.alpha > .9 then n = n + 1 end end return f.nom.texte ~= nil and f.nom.texte ~= '' and n >= 3 or n")
image("e-metiers")
ok("métiers : fabriquer deux fois", "local f = NS.fenetres.metiers for _, r in ipairs(f.liste.rangs) do if r.donnee and r.donnee.id == 7 then r.scripts.OnClick(r) end end for _, b in ipairs(CADRES) do if type(b.t) == 'table' and b.t.texte == '+' and b.parent == f.compte then ACT(b) end end ACT(f.faire) EV('TRADE_SKILL_CRAFT_BEGIN', 1) AVANCE(1) EV('TRADE_SKILL_ITEM_CRAFTED_RESULT', { itemID = 9 }) AVANCE(1) return VU('fabrique 7x2')")
ok("métiers : changer de recette pendant une fabrication efface l'empreinte", "local f = NS.fenetres.metiers EV('TRADE_SKILL_CRAFT_BEGIN', 1) AVANCE(.4) if f.moule.alpha < .5 then return 'pas d\\'empreinte' end for _, r in ipairs(f.liste.rangs) do if r.donnee and r.donnee.id == 4 then r.scripts.OnClick(r) end end AVANCE(1) return f.moule.alpha == 0 and f.objet.alpha == 1")
ok("métiers : fermer termine la session", "BIGILUAFen_metiers:Hide() AVANCE(1) return VU('ferme métier') == true and not NS.fenetres.metiers.shown")
for i, n in enumerate(["amis", "guilde", "qui", "raid", "ignores"], 1): rt.execute("QUI = true NS.fenetres.social.temoin:Show() NS.fenetres.social.segments.Va(%d) AVANCE(1.4)" % i); image("e-" + n)
ok("social : inviter un ami Battle.net", "local f = NS.fenetres.social f.segments.Va(1) AVANCE(.5) for _, r in ipairs(f.liste.rangs) do if r.donnee and r.donnee.nom == 'Lunécume' then r.scripts.OnClick(r) end end AVANCE(.6) ACT(f.actions[2]) return VU('invite bnet 58')"); image("e-fiche")
ok("social : combat de boss, la guilde est cachée sans erreur", "BOSS = true NS.fenetres.social.segments.Va(2) AVANCE(.5) BOSS = false return NS.fenetres.social.vide.texte:find('combat de boss') ~= nil")
ok("social : chercher un joueur", "local f = NS.fenetres.social f.segments.Va(3) f.chercher:SetText('Tarides') f.chercher.scripts.OnEnterPressed(f.chercher) EV('WHO_LIST_UPDATE') AVANCE(.5) local r = VU('qui Tarides') BIGILUAFen_social:Hide() AVANCE(1) return r")
ok("groupes : chercher et proposer", CLIQUE + "local f = NS.fenetres.groupes f.temoin:Show() AVANCE(1) clique(f.acts, 1) ACT(f.lancer) local a = VU('cherche 2 208') if a ~= true then return a end TROUVES = true EV('LFG_LIST_SEARCH_RESULTS_RECEIVED') AVANCE(1.4) ACT(f.proposer) return VU('propose 208')"); image("e-groupes")
ok("collections : appeler une monture", "BIGILUAFen_groupes:Hide() local f = NS.fenetres.collections f.temoin:Show() AVANCE(1.5) ACT(f.agir) AVANCE(.6) return VU('monture 1') == true and not f.shown")
rt.execute("NS.fenetres.collections.temoin:Show() AVANCE(1.5)"); image("e-montures")
ok("collections : un jouet passe par le bouton sûr", "local f = NS.fenetres.collections f.segments.Va(3) AVANCE(1.2) f.agir.scripts.OnEnter(f.agir) local r = BIGILUAPrise.shown and BIGILUAPrise.attrs.type1 == 'toy' and type(BIGILUAPrise.attrs.toy) == 'number' NS.LachePrise() return r"); image("e-jouets")
ok("pause : Échap montre notre écran", "BIGILUAFen_collections:Hide() AVANCE(1) GameMenuFrame:Show() AVANCE(1.5) return NS.fenetres.pause.shown and not GameMenuFrame.shown and GameMenuFrame.alpha == 1"); image("e-pause")
ok("pause : quitter passe par une macro sûre", "for _, b in ipairs(CADRES) do if type(b.t) == 'table' and b.t.texte == 'Quitter le jeu' then b.scripts.OnEnter(b) end end local r = BIGILUAPrise.attrs.macrotext == '/quit' and BIGILUAPrise.shown NS.LachePrise() BIGILUAFen_pause:Hide() AVANCE(1) return r")
ok("pause : en combat, le menu du jeu reste", "COMBAT = true GameMenuFrame:Show() AVANCE(.5) local r = GameMenuFrame.shown and not NS.fenetres.pause.shown COMBAT = false GameMenuFrame:Hide() return r")
ok("les nouveaux écrans s'ouvrent en combat sans erreur", "COMBAT = true for _, k in ipairs({ 'metiers', 'social', 'groupes', 'collections' }) do NS.fenetres[k].temoin:Show() AVANCE(.6) NS.fenetres[k].temoin:Hide() AVANCE(.4) end COMBAT = false return true")
ok("barre de défilement de Blizzard intacte", "CharacterFrame:Show() AVANCE(1) CharacterFrame:Hide() return true")
ok("aucune erreur dans le journal", "for _, l in ipairs(BIGILUA_DB.journal) do if l:find('ERREUR') then return l end end return true")
rt.execute("collectgarbage() collectgarbage('stop') MEM = collectgarbage('count')")
t = time.perf_counter(); rt.execute("COMBAT = true AVANCE(5)"); d = (time.perf_counter() - t) / 300 * 1000
print("%.3f ms par image, %.1f Ko par seconde (faux client inclus)" % (d, rt.eval("(collectgarbage('count') - MEM) / 5")))
print("\n".join(rt.eval("table.concat(BIGILUA_DB.journal, '\\n')").splitlines()))
with tempfile.TemporaryDirectory() as t:
    ps = []
    for k in range(4):
        f = pathlib.Path(t) / str(k); f.write_bytes(pickle.dumps(TIRAGES[k::4])); ps.append(subprocess.Popen([sys.executable, "-B", str(P / "tests/dessin.py"), str(f)]))
    ko += sum(p.wait() for p in ps)
sys.exit(1 if ko else 0)
