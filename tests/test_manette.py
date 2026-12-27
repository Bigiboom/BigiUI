# Usage : python -B tests/test_manette.py [partie]. Mode manette dans le faux client. Sans argument, les parties tournent en même temps.
import sys, os, pathlib, subprocess
ici = pathlib.Path(__file__).resolve().parent
PARTIES = ["croix", "mode", "nav", "nav2", "roue", "fenetres1", "fenetres2", "themes1", "themes2"]
if len(sys.argv) < 2:
    ps = [subprocess.Popen([sys.executable, "-B", __file__, p], stdout=subprocess.PIPE, stderr=subprocess.STDOUT) for p in PARTIES]
    ko = 0
    for x in ps: s = x.communicate()[0].decode("utf-8", "replace"); print(s, end=""); ko += x.returncode != 0
    sys.exit(1 if ko else 0)
sys.stdout.reconfigure(encoding="utf-8"); sys.path.insert(0, str(ici))
partie, ko = sys.argv[1], 0
MOCK = (ici / "simule_manette.lua").read_text(encoding="utf-8")
def monte(reglages="", branche=True, avant=""):
    os.environ["BIGILUA_REGLAGES"] = reglages
    import client
    rt = client.monte(avant=MOCK + avant); rt.execute((ici / "infobulle.lua").read_text(encoding="utf-8")); rt.execute("SOURIS = { -90, 700 } " + ("BRANCHE() AVANCE(1)" if branche else ""))
    rt.execute("VISE = function() return (NS.Manette.Visee()) end CLE = function() local _, c = NS.Manette.Visee() return c end LIE = function() local _, _, l = NS.Manette.Visee() return l end REND = function() for k, l in pairs(PRISES) do for _, x in ipairs(l) do if x.o == BIGILUAPad then return k .. ' encore prise' end end end return true end")
    return rt
def ok(nom, v):
    global ko
    if v is not True: ko += 1
    print("ok  " if v is True else "KO  ", nom, "" if v is True else v, flush=True)
def erreurs(rt):
    l = [x[9:300] for x in rt.eval("table.concat(BIGILUA_DB.journal, '\\n')").splitlines() if "ERREUR" in x or "BLOQU" in x]
    return True if not l else " | ".join(l[:3])
COMBAT = "COMBAT, CIBLE = true, true EV('PLAYER_REGEN_DISABLED') EV('PLAYER_TARGET_CHANGED') AVANCE(.5) "
CALME = "COMBAT, CIBLE = false, false EV('PLAYER_REGEN_ENABLED') EV('PLAYER_TARGET_CHANGED') AVANCE(.5) "
if partie == "croix":
    rt = monte(); x = rt.execute
    ok("le dessin du jeu est invisible, pas masqué", x("return GamepadMainActionBarFrame.shown and GamepadMainActionBarFrame.alpha == 0"))
    ok("les lames du clavier s'effacent", x("return BIGILUAVue.alpha < .01 and not BIGILUASecurise.shown"))
    ok("chaque groupe montre ses actions", x("local M = NS.Manette for k = 1, 4 do local l = M.CarteDevant(k) if l.slot ~= 180 + k then return k .. ' ' .. tostring(l.slot) end end return true"))
    ok("emplacements fixes du jeu", x("local M = NS.Manette for k = 5, 8 do local l = M.CarteDevant(k) if not l.gele or l.vide or not l.fixe.shown then return k end end return true"))
    ok("image d'interaction du jeu reprise", x("local t = GamepadMainActionBarFrame.PageUnit.actionBars.topBar.actionButtons[5].SpecialActionIcon t.shown = true t.texture = 'curseur' EV('PLAYER_SOFT_INTERACT_CHANGED') AVANCE(.2) local l = NS.Manette.CarteDevant(5) local a = l.icone.texture == 'curseur' and not l.fixe.shown t.shown = false AVANCE(.3) return a and l.fixe.shown"))
    x(COMBAT)
    ok("plein en combat", x("AVANCE(1) return NS.ouvertManette > .98"))
    ok("LT : le groupe passe devant", x("PAD('PADLTRIGGER', true) AVANCE(.4) local l, g = NS.Manette.CarteDevant(1) return g == 'leftBar' and l.slot == 189 and l.echelle > .95"))
    ok("LT + RT", x("PAD('PADRTRIGGER', true) AVANCE(.4) local l, g = NS.Manette.CarteDevant(1) PAD('PADLTRIGGER', false) PAD('PADRTRIGGER', false) AVANCE(.4) local _, h = NS.Manette.CarteDevant(1) return g == 'bottomBar' and l.slot == 205 and h == 'topBar'"))
    ok("quatrième groupe : seulement avec une gâchette", x("AVANCE(.6) local n, v = 0, nil for _, f in ipairs(CADRES) do if f.groupeC == 'bottomBar' then v = f break end end local a = v:GetAlpha() PAD('PADRTRIGGER', true) AVANCE(.6) local b = v:GetAlpha() PAD('PADRTRIGGER', false) AVANCE(.6) return a < .05 and b > .1 or a .. ' ' .. b"))
    ok("le sort part par le bouton du jeu", x("COUPS = {} TAPE('PADDUP') return COUPS[1] == 'natif:182' and #COUPS == 1 or table.concat(COUPS, ' ')"))
    ok("éclat à l'appui", x("local l = NS.Manette.CarteDevant(3) PAD('PADDRIGHT', true) AVANCE(.1) local a = l.e PAD('PADDRIGHT', false) return a > .5 or a"))
    ok("recharge dessinée par le jeu", x("FROID[181] = true EV('SPELL_UPDATE_COOLDOWN') AVANCE(.1) local l = NS.Manette.CarteDevant(1) local a = l.barre.duree == 'duree181' and l.reste.shown FROID[181] = nil AVANCE(.5) return a and not l.froid"))
    ok("hors de portée", x("local f = C_ActionBar.IsActionInRange C_ActionBar.IsActionInRange = function(s) return s ~= 182 end AVANCE(.4) local a = NS.Manette.CarteDevant(2).icone.teinte[2] < .5 C_ActionBar.IsActionInRange = f AVANCE(.4) return a and NS.Manette.CarteDevant(2).icone.teinte[2] == 1"))
    ok("ressource insuffisante", x("local f = C_ActionBar.IsUsableAction C_ActionBar.IsUsableAction = function() return false, true end EV('ACTIONBAR_UPDATE_USABLE') local t = NS.Manette.CarteDevant(2).icone.teinte C_ActionBar.IsUsableAction = f EV('ACTIONBAR_UPDATE_USABLE') return t[3] == 1 and t[1] < .5"))
    ok("proc : la lame s'allume, vibration", x("local v = VIBRE NS.Signale(C_Spell.GetSpellName(select(2, GetActionInfo(183))), true) AVANCE(.2) local l = NS.Manette.CarteDevant(3) local a = l.proc and l.jet.alpha > .2 and VIBRE > v NS.Signale(C_Spell.GetSpellName(select(2, GetActionInfo(183))), false) return a and not l.proc"))
    ok("page suivante", x("PAGEPAD(2) AVANCE(.2) local s = NS.Manette.CarteDevant(1).slot PAGEPAD(1) AVANCE(.2) return s == 213 or s"))
    ok("barre remplaçante (visée d'un allié)", x("REMPLACE = { 'friendlyTargetingBar', 'topBar' } EV('UPDATE_BONUS_ACTIONBAR') local l = NS.Manette.CarteDevant(1) local a, b = l.slot, NS.Manette.CarteDevant(6).gele REMPLACE = nil EV('UPDATE_BONUS_ACTIONBAR') return a == 213 and not b"))
    ok("créature contrôlée", x("REMPLACE = { 'possessBar', 'topBar' } EV('UPDATE_BONUS_ACTIONBAR') local l = NS.Manette.CarteDevant(1) local a = l.ordre == 1 and not l.vide REMPLACE = nil EV('UPDATE_BONUS_ACTIONBAR') return a"))
    x(CALME)
    ok("discrète au repos", x("AVANCE(5) return math.abs(NS.ouvertManette - .5) < .05 or NS.ouvertManette"))
    ok("masquée au repos si demandé", x("NS.db.manetteRepos = 'masquee' AVANCE(2) local a = NS.ouvertManette NS.db.manetteRepos = 'discrete' return a == 0"))
    ok("symboles PlayStation puis Nintendo", x("local function s(k) for _, f in ipairs(CADRES) do if f.k == k and f.Met then return f end end end NS.db.manetteSymboles = 'Shapes' NS.ManetteMaj() local a = s('PAD1').forme.shown and not s('PADLTRIGGER').forme.shown and s('PADLTRIGGER').lettre.texte == 'L2' NS.db.manetteSymboles = 'Reverse' NS.ManetteMaj() local b = s('PAD1').lettre.texte == 'B' NS.db.manetteSymboles = 'auto' NS.ManetteMaj() return a and b and s('PAD1').lettre.texte == 'A'"))
    ok("rien au-dessus de la minicarte ni du coin haut droit", x("for _, f in ipairs(CADRES) do local p, la = f, false while p do la = la or p == BIGILUAManette p = p.parent end if la and f.genre == 'Texture' then local l, b, r, t = RECT(f) if r and t > 400 then return 'monte à ' .. t end end end return true"))
    ok("points de combo", x("local f = UnitPowerType UnitPowerType = function() return 3, 'ENERGY' end EV('UNIT_DISPLAYPOWER', 'player') AVANCE(.2) UnitPowerType = f return NS.Manette.aCombo and NS.Manette.combo[1].alpha > 0"))
    ok("aucune erreur", erreurs(rt))
elif partie == "mode":
    rt = monte(branche=False); x = rt.execute
    ok("clavier au départ", x("return not NS.manette and not BIGILUAManette.shown and BIGILUAVue.alpha == 1 and CVARS.InputDeviceInterfaceStyle == '0'"))
    ok("la manette active le mode", x("BRANCHE() return NS.manette and MODE == 'Gamepad'"))
    ok("retour au clavier après le délai", x("EV('GAME_PAD_ACTIVE_CHANGED', false) AVANCE(2) local a = NS.manette AVANCE(3) return a and not NS.manette and BIGILUASecurise.shown"))
    ok("disposition du joueur reprise", x("AVANCE(1) return DISPO == 3 and DISPOSEES[#DISPOSEES] == 3"))
    ok("dessin du jeu rendu", x("return GamepadMainActionBarFrame.alpha == 1 and BIGILUAVue.alpha > .99 and not BIGILUAManette.shown"))
    ok("une courte pause ne bascule pas", x("BRANCHE() EV('GAME_PAD_ACTIVE_CHANGED', false) AVANCE(1) EV('GAME_PAD_ACTIVE_CHANGED', true) AVANCE(6) return NS.manette"))
    ok("jamais pendant un combat", x(COMBAT + "EV('GAME_PAD_ACTIVE_CHANGED', false) AVANCE(8) local a = NS.manette " + CALME + "AVANCE(5) return a and not NS.manette"))
    ok("manette saisie en combat : mode à la fin", x(COMBAT + "EV('GAME_PAD_ACTIVE_CHANGED', true) AVANCE(1) local a = NS.manette " + CALME + "AVANCE(1) return not a and NS.manette"))
    ok("mode changé par le jeu en combat : boutons remis après", x(COMBAT + "MODE = 'Mkb' EV('INPUT_DEVICE_INTERFACE_TRANSITION', 'Mkb', 'Gamepad') AVANCE(.5) local a = not NS.manette and not BIGILUASecurise.shown " + "NS.db.manetteMode = 'clavier' " + CALME + "AVANCE(.5) return a and BIGILUASecurise.shown"))
    ok("première manette : question posée, rien d'imposé", x("NS.db.manetteMode = 'demande' NS.ManetteMaj() AVANCE(1) EV('GAME_PAD_DISCONNECTED') EV('GAME_PAD_ACTIVE_CHANGED', true) AVANCE(1) local f = BIGILUADemandeManette local a = f and f.shown and not NS.manette and f.scripts.OnGamePadButtonDown(f, 'PADDUP') == true EV('PLAYER_REGEN_DISABLED') COMBAT = true AVANCE(1) a = a and not f.shown COMBAT = false EV('PLAYER_REGEN_ENABLED') AVANCE(1) a = a and f.shown f.scripts.OnGamePadButtonDown(f, 'PAD1') AVANCE(1) return a and NS.manette and not f.shown and NS.db.manetteMode == 'auto'"))
    ok("mode choisi dans les options du jeu : respecté", x("NS.db.manetteMode = 'clavier' NS.ManetteMaj() AVANCE(2) NS.db.manetteMode = 'demande' MODE = 'Gamepad' EV('INPUT_DEVICE_INTERFACE_TRANSITION', 'Gamepad', 'Mkb') AVANCE(1) EV('GAME_PAD_ACTIVE_CHANGED', true) AVANCE(1) EV('PLAYER_REGEN_ENABLED') AVANCE(1) return NS.manette and MODE == 'Gamepad' and not BIGILUADemandeManette.shown"))
    ok("manette débranchée", x("NS.db.manetteMode = 'auto' BRANCHE() local a = NS.manette EV('GAME_PAD_DISCONNECTED') AVANCE(.5) return a and not NS.manette"))
    ok("toujours manette, toujours clavier", x("NS.db.manetteMode = 'manette' NS.ManetteMaj() AVANCE(.5) local a = NS.manette NS.db.manetteMode = 'clavier' NS.ManetteMaj() AVANCE(.5) return a and not NS.manette"))
    ok("refus du jeu : noté, sans insister", x("REFUSMODE = true NS.db.manetteMode = 'manette' NS.ManetteMaj() AVANCE(3) return not NS.manette and NS.Manette.refus and table.concat(BIGILUA_DB.journal):find('garde son mode') ~= nil"))
    ok("aucune erreur", erreurs(rt))
    rt = monte("BIGILUA_DB.eteints = { manette = true }"); x = rt.execute
    ok("module éteint : tout reste au jeu", x("OpenAllBags() AVANCE(1) return not NS.manette and BIGILUAManette == nil and BIGILUASecurise.shown"))
    ok("module éteint : aucune erreur", erreurs(rt))
    rt = monte("BIGILUA_DB.eteints = { lames = true, roue = true, ['postures et familier'] = true }"); x = rt.execute
    ok("sans lames ni roue", x("OpenAllBags() AVANCE(1) TAPE('PADDRIGHT') TAPE('PAD2') AVANCE(.5) return NS.manette and LIE() == false"))
    ok("sans lames ni roue : aucune erreur", erreurs(rt))
elif partie == "nav":
    rt = monte(); x = rt.execute
    ok("sans fenêtre, aucune touche prise", x("return REND()"))
    ok("sacs ouverts : anneau sur le premier objet", x("OpenAllBags() AVANCE(1) return CLE() == 'sacs' and VISE().genre == 'ItemButton' and TOUCHES.PAD1 == 'BIGILUAPad_PAD1' and BIGILUAAnneau.alpha > .9"))
    ok("droite puis bas", x("local a = VISE() TAPE('PADDRIGHT') local b = VISE() TAPE('PADDDOWN') local c = VISE() local ax, ay = a:GetCenter() local bx, by = b:GetCenter() local cx, cy = c:GetCenter() return bx > ax and math.abs(by - ay) < 2 and cy < by - 10 and math.abs(cx - bx) < 30"))
    ok("l'anneau rejoint l'élément", x("AVANCE(.5) local a, b = BIGILUAAnneau:GetCenter() local c, d = VISE():GetCenter() local e, f = BIGILUAAnneau:GetEffectiveScale(), VISE():GetEffectiveScale() return math.abs(a * e - c * f) < 3 and math.abs(b * e - d * f) < 3"))
    ok("répétition quand on maintient", x("local a = VISE() TAPE('PADDLEFT') local x0 = VISE():GetCenter() PAD('PADDRIGHT', true) AVANCE(.9) PAD('PADDRIGHT', false) AVANCE(.05) local x1 = VISE():GetCenter() AVANCE(.5) return x1 - x0 > 150 and VISE():GetCenter() == x1 or x1 - x0"))
    ok("bord : rien ne bouge, vibration", x("for i = 1, 12 do TAPE('PADDRIGHT') end local a, v = VISE(), VIBRE TAPE('PADDRIGHT') return VISE() == a and VIBRE > v"))
    ok("A clique, X clique à droite", x("local b, v = VISE() b.scripts.OnClick = function(_, s) v = (v or '') .. s end TAPE('PAD1') TAPE('PAD3') b.scripts.OnClick = nil return v == 'LeftButtonRightButton' or tostring(v)"))
    ok("B ferme et rend les touches", x("TAPE('PAD2') AVANCE(.6) return not BIGILUAFen_sacs.shown and REND() and TOUCHES.PAD1 == nil"))
    ok("combat : tout est rendu aussitôt", x("OpenAllBags() AVANCE(.8) local a = LIE() EV('PLAYER_REGEN_DISABLED') local r = REND() COMBAT = true AVANCE(1) COUPS = {} TAPE('PADDUP') local b = COUPS[1] == 'natif:182' return a and r == true and b or tostring(r)"))
    ok("combat fini : la navigation revient", x("COMBAT = false EV('PLAYER_REGEN_ENABLED') AVANCE(.5) local a = LIE() CloseAllBags() AVANCE(.5) return a and REND()"))
    ok("bouton encore enfoncé à la fermeture", x("OpenAllBags() AVANCE(.8) PAD('PAD1', true) CloseAllBags() AVANCE(.5) local a = TOUCHES.PAD1 PAD('PAD1', false) AVANCE(.2) return a == 'BIGILUAPad_PAD1' and REND()"))
    ok("sort du grimoire : bouton sécurisé", x("BIGILUAMenu_bookopen:Click() AVANCE(1.2) for i = 1, 4 do if VISE() and VISE().donnee and VISE().donnee.id then break end TAPE('PADDRIGHT') end COUPS = {} TAPE('PAD1') return COUPS[1] and COUPS[1]:find('^spell:') ~= nil or 'visé ' .. tostring(CLE()) .. ' ' .. tostring(COUPS[1])"))
    ok("Y : poser le sort sur la croix", x("local id = VISE().donnee.i TAPE('PAD4') AVANCE(.3) local a = GetCursorInfo() PAD('PADLTRIGGER', true) AVANCE(.2) TAPE('PADDUP') PAD('PADLTRIGGER', false) AVANCE(.3) return a == 'spell' and ACTIONS[190] and ACTIONS[190][1] == 'spell' and ACTIONS[190][2] > 1000 and not GetCursorInfo() and LIE()"))
    ok("B annule la pose", x("TAPE('PAD4') AVANCE(.3) local a = NS.Manette.pose TAPE('PAD2') AVANCE(.3) return a and not NS.Manette.pose and not GetCursorInfo() and NS.fenetres.grimoire.temoin.shown"))
    ok("combat pendant la pose", x("TAPE('PAD4') AVANCE(.2) EV('PLAYER_REGEN_DISABLED') COMBAT = true AVANCE(.5) local a = not NS.Manette.pose and REND() COMBAT = false EV('PLAYER_REGEN_ENABLED') AVANCE(.3) return a"))
    ok("retour au clavier fenêtre ouverte", x("AVANCE(.3) local a = LIE() NS.db.manetteMode = 'clavier' NS.ManetteMaj() AVANCE(.5) return a and REND() and BIGILUAAnneau.alpha == 0"))
    ok("aucune erreur", erreurs(rt))
elif partie == "nav2":
    rt = monte(); x = rt.execute
    ok("personnage : onglets LB et RB", x("BIGILUAMenu_user:Click() AVANCE(1) local s = NS.fenetres.perso.segments TAPE('PADRSHOULDER') local a = s.choisi TAPE('PADLSHOULDER') return a == 2 and s.choisi == 1"))
    ok("personnage : l'anneau part de l'équipement", x("TAPE('PAD2') AVANCE(.6) BIGILUAMenu_user:Click() AVANCE(1.2) local _, b = VISE():GetCenter() local p = VISE():GetParent() return b > 200 and not (p.boutons and p.Va) or b"))
    ok("équipement : clic droit sécurisé", x("AVANCE(.5) COUPS = {} TAPE('PAD3') return COUPS[1] and COUPS[1]:find('^item:') ~= nil or tostring(COUPS[1])"))
    ok("longue liste : la ligne suivante arrive toujours", x("TAPE('PAD2') AVANCE(.5) PLEIN() BIGILUAMenu_pawprint:Click() AVANCE(1.2) for i = 1, 4 do if VISE() and VISE().donnee then break end TAPE('PADDDOWN') end local l = NS.fenetres.collections.liste local d0 for i, d in ipairs(l.donnees) do if d == VISE().donnee then d0 = i end end PAD('PADDDOWN', true) AVANCE(3) PAD('PADDDOWN', false) AVANCE(.5) local d1 for i, d in ipairs(l.donnees) do if d == VISE().donnee then d1 = i end end return d0 and d1 and d1 - d0 >= 18 or tostring(d0) .. ' ' .. tostring(d1)"))
    ok("l'élément visé reste visible", x("local l = NS.fenetres.collections.liste local a, b = VISE():GetTop(), l:GetTop() return a <= b + 3 and VISE():GetBottom() >= l:GetBottom() - 3"))
    ok("gâchette : défilement", x("local l = NS.fenetres.collections.liste local y = l.but TAPE('PADRTRIGGER') AVANCE(.4) return l.but > y + 100"))
    ok("stick droit : défilement continu", x("local l = NS.fenetres.collections.liste local y = l.but STICK(0, -1) AVANCE(.3) STICK(0, 0) AVANCE(.3) return l.but > y + 100"))
    ok("réglages : page suivante", x("TAPE('PAD2') AVANCE(.5) NS.Fenetre('lames') AVANCE(.6) TAPE('PADRSHOULDER') AVANCE(.3) return NS.pageFenetre == 'roue' or NS.pageFenetre"))
    ok("réglages : une case", x("NS.Fenetre('manette') AVANCE(.5) local o for _, p in ipairs(NS.Catalogue()) do if p.cle == 'manette' then for _, q in ipairs(p) do if q.cle == 'manettePetits' then o = q end end end end for i = 1, 25 do if VISE() == o.ligne then break end TAPE(i == 1 and 'PADDRIGHT' or 'PADDDOWN') AVANCE(.25) end if VISE() ~= o.ligne then return 'jamais atteinte' end TAPE('PAD1') return NS.db.manettePetits == false"))
    ok("réglages : un curseur", x("for i = 1, 25 do TAPE('PADDDOWN') AVANCE(.25) local n = VISE() if n.c and n.t and n.t.texte == 'Vibrations' then break end end TAPE('PADDRIGHT') if VISE().genre ~= 'Slider' then local l, b, r, t = RECT(VISE()) return VISE().genre .. ' ' .. tostring(VISE().t and VISE().t.texte) .. ' ' .. l .. ' ' .. b .. ' ' .. r end local v = NS.db.manetteVibre TAPE('PADDRIGHT') TAPE('PADDRIGHT') return NS.db.manetteVibre > v"))
    ok("champ de saisie : A écrit, B quitte le champ", x("BIGILUAFenetre:Hide() AVANCE(.5) CHUCHOTE('Marchevent', 'Bonjour') AVANCE(1) local n = VISE() if n.genre ~= 'EditBox' then return n.genre end TAPE('PAD1') local a = GetCurrentKeyBoardFocus() == n TAPE('PAD2') return a and GetCurrentKeyBoardFocus() == nil and BIGILUAMessage1.shown"))
    ok("carte : stick et gâchettes", x("TAPE('PAD2') AVANCE(.6) BIGILUAMenu_mappe:Click() AVANCE(1) local a = CLE STICK(1, 0) AVANCE(.3) STICK(0, 0) TAPE('PADRTRIGGER') AVANCE(.3) TAPE('PAD2') AVANCE(.6) return not BIGILUACarte.shown and REND()"))
    ok("marchand rafraîchi : les touches reprises par le jeu reviennent à l'anneau", x("""PNJ = 'Kauth' EV('MERCHANT_SHOW') AVANCE(1.2) if not LIE() then return 'rien de lié' end
      local function vole(k) SetOverrideBindingClick(UIParent, true, k, 'InputFunctionBindingButton_' .. k, 'LeftButton') end
      vole('PAD1') AVANCE(.05) local a = TOUCHES.PAD1 vole('PAD2') AVANCE(.3) local b = TOUCHES.PAD2
      local n, vrai = 0, GetBindingAction GetBindingAction = function() n = n + 1 return 'AUTRE' end AVANCE(3) GetBindingAction = vrai AVANCE(3)
      EV('MERCHANT_CLOSED') AVANCE(.8) return a == 'BIGILUAPad_PAD1' and b == 'BIGILUAPad_PAD2' and n < 200 or tostring(a) .. ' ' .. tostring(b) .. ' ' .. n"""))
    ok("liste rafraîchie : l'anneau reste sur l'article et relit celui qui le remplace", x("""local L = { 'Vieux', 'Milieu', 'Recent' } GetNumBuybackItems = function() return #L end GetBuybackItemInfo = function(i) if L[i] then return L[i], 1, 100, 1 end end GetBuybackItemLink = function() end
      PNJ = 'Kauth' EV('MERCHANT_SHOW') AVANCE(1.2) local f = NS.fenetres.marchand f.segments.Va(2) AVANCE(1) local r = f.liste.rangs[1] for _ = 1, 12 do if VISE().donnee then break end TAPE('PADDDOWN') AVANCE(.3) end
      local v = VISE() if not v.donnee then return 'pas dans la liste' end local lu, vrai = 0, v.scripts.OnEnter v.scripts.OnEnter = function(...) lu = lu + 1 return vrai(...) end
      EV('MERCHANT_UPDATE') AVANCE(.5) local a, meme = lu, VISE() == v L = { 'Autre', 'Encore', 'Neuf' } EV('MERCHANT_UPDATE') AVANCE(.5) local b = lu v.scripts.OnEnter = vrai EV('MERCHANT_CLOSED') AVANCE(.8) return a == 0 and meme and b == 1 or a .. ' ' .. tostring(meme) .. ' ' .. b"""))
    ok("infobulles coupées", x("NS.db.manetteBulle = false OpenAllBags() AVANCE(.6) TAPE('PADDRIGHT') local a = GameTooltip.shown NS.db.manetteBulle = true CloseAllBags() AVANCE(.4) return not a"))
    ok("colonne du lanceur", x("BIGILUAPadOutils:Click() AVANCE(1) local a = CLE() AVANCE(5) local b = CLE() TAPE('PAD2') AVANCE(1.5) return a == 'outils' and b == 'outils' and REND() or tostring(a) .. tostring(b)"))
    ok("aucune erreur", erreurs(rt))
elif partie == "roue":
    rt = monte(); x = rt.execute
    ok("bouton libre choisi seul", x("return NS.Manette.ToucheRoue() == 'PADPADDLE1' and TOUCHES.PADPADDLE1 == 'BIGILUARoue'"))
    ok("aucune touche du jeu volée", x("NATIVES.PADPADDLE1 = 'JUMP' NATIVES.PADPADDLE2 = 'JUMP' NATIVES.PADPADDLE3 = 'JUMP' NATIVES.PADPADDLE4 = 'JUMP' ClearOverrideBindings(BIGILUATete or UIParent) for k in pairs(PRISES) do PRISES[k] = {} end local a = NS.Manette.ToucheRoue() NATIVES.PADPADDLE1 = nil NS.RoueTouche() return a == nil or a"))
    ok("deux étapes : familles puis actions, douze directions au plus", x("local a, n = BIGILUARoue.attrs, {} if not a.etages then return 'dense' end for i = 1, a.compte do n[a['f' .. i]] = (n[a['f' .. i]] or 0) + 1 end for k = 1, a.fcompte do if not n[k] or n[k] > 12 then return k end end return a.fcompte >= 3 or a.fcompte"))
    x("APPUIE = function() PAD('PADPADDLE1', true) AVANCE(.2) end LACHE = function() PAD('PADPADDLE1', false) AVANCE(.2) end VA = function(p, i) local a = BIGILUARoue.attrs STICK(a[p .. 'x' .. i] / a.rayon, a[p .. 'y' .. i] / a.rayon) AVANCE(.2) end DEUX = function(q) local a = BIGILUARoue.attrs for i = 1, a.compte do if q(i, a) then APPUIE() VA('f', a['f' .. i]) LACHE() local reste = BIGILUACadreRoue.shown VA('', i) APPUIE() LACHE() STICK(0, 0) return i, reste end end end")
    ok("deux étapes : une action part", x("LANCE = nil local i, reste = DEUX(function(i, a) return a['s' .. i] end) return reste and LANCE == BIGILUARoue.attrs['s' .. i] and not BIGILUACadreRoue.shown or tostring(LANCE)"))
    ok("deux étapes : en combat aussi", x(COMBAT + "LANCE = nil local i, reste = DEUX(function(i, a) return a['s' .. i] and i > 14 end) local v = reste and LANCE == BIGILUARoue.attrs['s' .. i] and not BIGILUACadreRoue.shown " + CALME + "return v"))
    ok("combat verrouillé d'avance : stick recentré, rien ne part", x("LANCE = nil local a = BIGILUARoue.attrs local i for k = 1, a.compte do if a['s' .. k] then i = k break end end APPUIE() VA('f', a['f' .. i]) LACHE() VA('', i) COMBAT = true EV('PLAYER_REGEN_DISABLED') STICK(0, 0) AVANCE(.05) APPUIE() LACHE() COMBAT = false EV('PLAYER_REGEN_ENABLED') AVANCE(.5) return LANCE == nil or tostring(LANCE)"))
    ok("deux étapes : stick au centre, elle se ferme sans rien lancer", x("LANCE = nil APPUIE() VA('f', 1) LACHE() local a = BIGILUACadreRoue.shown STICK(0, 0) AVANCE(.5) APPUIE() LACHE() return a and LANCE == nil and not BIGILUACadreRoue.shown"))
    ok("stick de caméra changé en combat : dessin et bouton restent d'accord, puis changent ensemble", x(COMBAT + "STICKS[1] = { x = 0, y = 0, len = 0 } local vrai = C_GamePad.StickIndexToConfigName C_GamePad.StickIndexToConfigName = function(i) return i == 1 and 'Movement' or 'Camera' end EV('GAME_PAD_CONFIGS_CHANGED') local a, b = NS.Manette.rangStick, BIGILUARoue.attrs.stick " + CALME + "local c, d = NS.Manette.rangStick, BIGILUARoue.attrs.stick C_GamePad.StickIndexToConfigName = vrai EV('GAME_PAD_CONFIGS_CHANGED') local e, f = NS.Manette.rangStick, BIGILUARoue.attrs.stick return a == 2 and b == 2 and c == 1 and d == 1 and e == 2 and f == 2 or table.concat({ a, b, c, d, e, f }, ' ')"))
    ok("commande posée sur le bouton de la roue : elle passe au bouton libre suivant", x("NATIVES.PADPADDLE1 = 'JUMP' EV('UPDATE_BINDINGS') AVANCE(.2) local a, b = TOUCHES.PADPADDLE1, TOUCHES.PADPADDLE2 NATIVES.PADPADDLE2 = nil NATIVES.PADPADDLE1 = 'JUMP' EV('UPDATE_BINDINGS') AVANCE(.2) local c = TOUCHES.PADPADDLE2 NATIVES.PADPADDLE1 = nil EV('UPDATE_BINDINGS') AVANCE(.2) return a ~= 'BIGILUARoue' and c == 'BIGILUARoue' and TOUCHES.PADPADDLE1 == 'BIGILUARoue' or tostring(a) .. ' ' .. tostring(c)"))
    ok("deux étapes : aucune icône ne se chevauche", x("local a = BIGILUARoue.attrs for i = 1, a.compte do for j = i + 1, a.compte do if a['f' .. i] == a['f' .. j] and ((a['x' .. i] - a['x' .. j]) ^ 2 + (a['y' .. i] - a['y' .. j]) ^ 2) ^ .5 < 80 then return i .. ' ' .. j end end end return true"))
    ok("roue inchangée : une reconstruction ne la ferme pas", x("AVANCE(1) APPUIE() VA('f', 1) LACHE() NS.RoueRemplit() AVANCE(.1) local v = BIGILUACadreRoue.shown STICK(0, 0) AVANCE(.5) APPUIE() LACHE() return v and not BIGILUACadreRoue.shown"))
    ok("deux appuis trop rapides, stick tenu : rien ne part", x("LANCE, COUPS = nil, {} local f = BIGILUARoue.attrs['f' .. BIGILUARoue.attrs.compte] APPUIE() VA('f', f) PAD('PADPADDLE1', false) PAD('PADPADDLE1', true) AVANCE(.03) PAD('PADPADDLE1', false) local a = LANCE == nil and BIGILUACadreRoue.shown STICK(0, 0) AVANCE(.5) APPUIE() LACHE() return a and LANCE == nil and not BIGILUACadreRoue.shown"))
    ok("deux appuis rapides en combat, stick tenu : rien ne part", x(COMBAT + "LANCE = nil local f = BIGILUARoue.attrs['f' .. BIGILUARoue.attrs.compte] APPUIE() VA('f', f) LACHE() AVANCE(2) APPUIE() LACHE() local a = LANCE == nil and BIGILUACadreRoue.shown APPUIE() LACHE() local b = LANCE ~= nil and not BIGILUACadreRoue.shown STICK(0, 0) " + CALME + "return a and b or tostring(a) .. tostring(b)"))
    ok("roue oubliée : elle se ferme seule", x("AVANCE(1) APPUIE() VA('f', 1) LACHE() STICK(0, 0) AVANCE(3) local a = BIGILUACadreRoue.shown AVANCE(7) return a and not BIGILUACadreRoue.shown"))
    ok("roue : mort du joueur et véhicule surveillés", x("return ETATS.ferme and ETATS.ferme:find('@player,dead', 1, true) ~= nil and ETATS.ferme:find('vehicleui', 1, true) ~= nil"))
    ok("touche de la roue changée : elle se ferme", x("APPUIE() VA('f', 1) LACHE() STICK(0, 0) local a = BIGILUACadreRoue.shown NS.RoueTouche() return a and not BIGILUACadreRoue.shown"))
    ok("écran déjà ouvert : la roue passe à un autre", x("NS.Ouvre = nil BIGILUAMenu_user:Click() AVANCE(1) APPUIE() VA('f', 1) LACHE() AVANCE(.5) local v = NS.Occupe() and BIGILUACadreRoue.shown STICK(0, 0) AVANCE(.5) APPUIE() LACHE() TAPE('PAD2') AVANCE(1) return v"))
    ok("icône d'une macro qui change : relue à l'ouverture", x("local a = C_ActionBar.GetActionTexture C_ActionBar.GetActionTexture = function() return 777 end APPUIE() local n = 0 for _, k in ipairs({ BIGILUACadreRoue:GetChildren() }) do if k.slot and not k.ecran and k.t.texture == 777 then n = n + 1 end end C_ActionBar.GetActionTexture = a LACHE() return n > 5 or n"))
    ok("combat : la confirmation demandée est écrite", x(COMBAT + "local f = BIGILUARoue.attrs['f' .. BIGILUARoue.attrs.compte] APPUIE() VA('f', f) LACHE() AVANCE(.5) local s = BIGILUACadreRoue.aide:GetText() STICK(0, 0) AVANCE(.2) APPUIE() LACHE() " + CALME + "return s == 'Appuyer deux fois' or s"))
    ok("étape 2 : chaque action porte son nom, sans chevauchement", x("AVANCE(1) APPUIE() VA('f', 1) LACHE() local l = {} for _, k in ipairs({ BIGILUACadreRoue:GetChildren() }) do if k.nom_ and k.nom_:IsShown() and k:IsShown() then if k.nom_:GetText() == '' then return 'sans nom' end l[#l + 1] = k end end local mal for i, a in ipairs(l) do for j = i + 1, #l do local b = l[j] if a.x * b.x > 0 and math.abs(a.y - b.y) < 20 then mal = a.nom_:GetText() end end end STICK(0, 0) AVANCE(.5) APPUIE() LACHE() return #l >= 3 and not mal or mal or #l"))
    ok("noms de la roue désactivés : aucun", x("NS.db.manetteRoueNoms = false APPUIE() VA('f', 1) LACHE() local n = 0 for _, k in ipairs({ BIGILUACadreRoue:GetChildren() }) do if k.nom_ and k.nom_:IsShown() then n = n + 1 end end NS.db.manetteRoueNoms = true STICK(0, 0) AVANCE(.5) APPUIE() LACHE() return n == 0 or n"))
    ok("roue refaite à l'étape 2 : elle se ferme et rien ne part", x("AVANCE(1) LANCE, COUPS = nil, {} APPUIE() VA('f', 1) LACHE() local a = BIGILUACadreRoue.shown BIGILUACadreRoue.signe_ = nil NS.RoueRemplit() AVANCE(.1) local b = BIGILUACadreRoue.shown LACHE() STICK(0, 0) return a and not b and LANCE == nil and BIGILUARoue.attrs.type == nil or tostring(LANCE) .. tostring(BIGILUARoue.attrs.type)"))
    ok("roue refaite pendant le premier appui : rien ne part", x("LANCE = nil APPUIE() VA('f', 1) BIGILUACadreRoue.signe_ = nil NS.RoueRemplit() LACHE() STICK(0, 0) return LANCE == nil and BIGILUARoue.attrs.type == nil and not BIGILUACadreRoue.shown"))
    ok("combat qui commence : le choix retenu est oublié", x("LANCE = nil local a = BIGILUARoue.attrs local i for n = 1, a.compte do if a['s' .. n] then i = n break end end APPUIE() VA('f', a['f' .. i]) LACHE() VA('', i) local tenu = a.garde EV('PLAYER_REGEN_DISABLED') local vide = a.garde " + COMBAT + "STICK(0, 0) AVANCE(5) APPUIE() LACHE() local v = LANCE " + CALME + "return tenu ~= nil and vide == nil and v == nil and not BIGILUACadreRoue.shown or tostring(tenu) .. tostring(vide) .. tostring(v)"))
    ok("retour au clavier à l'étape 2 : la roue se ferme", x("AVANCE(1) APPUIE() VA('f', 1) LACHE() STICK(0, 0) local a = BIGILUACadreRoue.shown NS.db.manetteMode = 'clavier' NS.ManetteMaj() AVANCE(1) local b = BIGILUACadreRoue.shown NS.db.manetteMode = 'auto' BRANCHE() AVANCE(1) return a and not b and NS.manette and true or tostring(a) .. tostring(b) .. tostring(NS.manette)"))
    x("NS.db.manetteRoueVue = 'dense' NS.RoueRemplit()")
    ok("écrans dans la roue", x("local n = 0 for i = 1, BIGILUARoue.attrs.compte do if BIGILUARoue.attrs['c' .. i] then n = n + 1 end end return n >= 11 or n"))
    ok("aucune icône ne se chevauche", x("local a = BIGILUARoue.attrs for i = 1, a.compte do for j = i + 1, a.compte do local d = ((a['x' .. i] - a['x' .. j]) ^ 2 + (a['y' .. i] - a['y' .. j]) ^ 2) ^ .5 if d < 41 then return i .. ' ' .. j .. ' ' .. d end end end return true"))
    VERS = "VERS = function(i) local a = BIGILUARoue.attrs STICK(a['x' .. i] / a.rayon, a['y' .. i] / a.rayon) end RANG = function(q) for i = 1, BIGILUARoue.attrs.compte do if q(i, BIGILUARoue.attrs) then return i end end end "
    x(VERS)
    ok("stick visé : l'écran s'ouvre", x("local i = RANG(function(i, a) return a['c' .. i] and a['c' .. i]:find('_user') end) PAD('PADPADDLE1', true) AVANCE(.3) VERS(i) AVANCE(.1) local a = BIGILUACadreRoue.shown PAD('PADPADDLE1', false) STICK(0, 0) AVANCE(.8) local b = NS.fenetres.perso.temoin.shown TAPE('PAD2') AVANCE(.6) return a and b and not BIGILUACadreRoue.shown"))
    ok("stick au centre : rien", x("AVANCE(1) COUPS = {} LANCE = nil PAD('PADPADDLE1', true) AVANCE(.3) PAD('PADPADDLE1', false) AVANCE(.2) return LANCE == nil and REND()"))
    ok("stick relâché juste avant le bouton", x("LANCE = nil local i = RANG(function(i, a) return a['s' .. i] end) PAD('PADPADDLE1', true) AVANCE(.2) VERS(i) AVANCE(.2) STICK(0, 0) AVANCE(.1) PAD('PADPADDLE1', false) return LANCE == BIGILUARoue.attrs['s' .. i] or tostring(LANCE)"))
    ok("en combat : une action part", x(COMBAT + "LANCE = nil local i = RANG(function(i, a) return a['s' .. i] end) PAD('PADPADDLE1', true) AVANCE(.2) VERS(i) AVANCE(.2) PAD('PADPADDLE1', false) STICK(0, 0) local v = LANCE == BIGILUARoue.attrs['s' .. i] " + CALME + "return v"))
    ok("bouton réglable, ou aucun", x("NS.db.manetteRoue = 'PADLSTICK' NS.ManetteMaj() local a = TOUCHES.PADLSTICK NS.db.manetteRoue = 'aucun' NS.ManetteMaj() return a == 'BIGILUARoue' and TOUCHES.PADLSTICK == nil and TOUCHES.PADPADDLE1 == nil"))
    ok("au clavier, la roue suit de nouveau la souris", x("NS.db.manetteMode = 'clavier' NS.ManetteMaj() AVANCE(.6) return BIGILUARoue.attrs.manette == nil and TOUCHES['T'] == 'BIGILUARoue'"))
    x("NS.db.manetteMode = 'auto' BRANCHE() PNJ = 'Sorine' Q = { titre = 'Loups', recit = 'Suivez les traces.', objectif = '8 crocs', choix = 0, objets = 1, xp = 10, or_ = 20, cout = 0, requis = 0 } ")
    ok("quête : A accepte", x("APPELS = {} EV('QUEST_DETAIL') AVANCE(1) local a = VISE() == BIGILUAQuete.oui TAPE('PAD1') return a and table.concat(APPELS, ' '):find('AcceptQuest') ~= nil or table.concat(APPELS, ' ')"))
    ok("quête : récompense choisie, puis Terminer", x("BIGILUAQuete:Hide() AVANCE(.5) Q.choix = 3 APPELS = {} EV('QUEST_COMPLETE') AVANCE(1) TAPE('PADDRIGHT') TAPE('PAD1') AVANCE(.5) local a = VISE() == BIGILUAQuete.oui TAPE('PAD1') return a and table.concat(APPELS, ' '):find('GetQuestReward2') ~= nil or tostring(a) .. table.concat(APPELS, ' ')"))
    ok("quête : B ferme", x("BIGILUAQuete:Hide() AVANCE(.5) Q.choix = 0 EV('QUEST_DETAIL') AVANCE(1) TAPE('PAD2') AVANCE(1) return REND()"))
    ok("aucune erreur", erreurs(rt))
    # Session à part : certaines directions ouvrent une page.
    rt = monte(); x = rt.execute
    x("APPUIE = function() PAD('PADPADDLE1', true) AVANCE(.2) end LACHE = function() PAD('PADPADDLE1', false) AVANCE(.2) end VA = function(p, i) local a = BIGILUARoue.attrs STICK(a[p .. 'x' .. i] / a.rayon, a[p .. 'y' .. i] / a.rayon) AVANCE(.2) end DEUX = function(q) local a = BIGILUARoue.attrs for i = 1, a.compte do if q(i, a) then APPUIE() VA('f', a['f' .. i]) LACHE() local reste = BIGILUACadreRoue.shown VA('', i) APPUIE() LACHE() STICK(0, 0) return i, reste end end end")
    ok("combat : « Appuyer deux fois » dit toujours vrai, quel que soit l'angle du stick", x(COMBAT + "local s, faux, dits = BIGILUACadreRoue, nil, 0 for f = 1, math.min(2, BIGILUARoue.attrs.fcompte) do for g = 0, 350, 10 do LANCE = nil APPUIE() VA('f', f) LACHE() STICK(math.cos(math.rad(g)), math.sin(math.rad(g))) AVANCE(.05) local dit = s.aide.texte == 'Appuyer deux fois' if dit then dits = dits + 1 end APPUIE() LACHE() if dit ~= (s.shown and true or false) then faux = faux or f .. ' à ' .. g .. '°, annoncé ' .. tostring(dit) end if s.shown then STICK(0, 0) AVANCE(.05) APPUIE() LACHE() end STICK(0, 0) AVANCE(.05) end end " + CALME + "return faux or dits > 0 or 'jamais vu'"))
elif partie.startswith("fenetres"):
    F = [("personnage", "BIGILUAMenu_user:Click()"), ("grimoire", "BIGILUAMenu_bookopen:Click()"), ("talents", "BIGILUAMenu_sparkles:Click()"), ("journal", "BIGILUAMenu_scrolltext:Click()"), ("metiers", "METIER = 1 EV('TRADE_SKILL_SHOW')"), ("groupes", "BIGILUAMenu_castle:Click()"), ("social", "NS.Bascule('social', 1)"), ("collections", "BIGILUAMenu_pawprint:Click()"),
        ("marchand", "PNJ = 'Kauth' EV('MERCHANT_SHOW')"), ("courrier", "EV('MAIL_SHOW')"), ("banque", "PNJ = 'Ondine' EV('BANKFRAME_OPENED')"), ("butin", "EV('LOOT_OPENED', false)"), ("pause", "GameMenuFrame:Show()"), ("réglages", "NS.Fenetre('themes')"), ("grande carte", "if NS.CarteBascule then NS.CarteOuvre() end"), ("déplacement", "NS.Deplacer()"), ("sacs", "OpenAllBags()")]
    for nom, ouvre in F[int(partie[-1]) - 1::2]:
        rt = monte(); rt.execute(ouvre + " AVANCE(1.2)")
        ok(nom + " : parcourue sans clic perdu", rt.execute("if not LIE() then return 'touches non prises' end local vus, n = {}, 0 for i = 1, 36 do local k = ({ 'PADDDOWN', 'PADDDOWN', 'PADDRIGHT', 'PADDDOWN', 'PADDLEFT', 'PADDUP' })[i % 6 + 1] TAPE(k) AVANCE(.06) local v = VISE() if v and not vus[v] then vus[v] = true n = n + 1 end if v and not v:IsShown() then return 'élément masqué' end end NOMBRE = n return n >= 2 or CLE() == 'carte' or CLE() == nil or n .. ' éléments'"))
        ok(nom + " : B rend la main", rt.execute("for i = 1, 5 do if LIE() then TAPE('PAD2') AVANCE(.7) end end return REND() and not LIE() or CLE()"))
        ok(nom + " : aucune erreur", erreurs(rt))
else:
    for t in ("givre", "encre", "braise", "brume", "legende")[int(partie[-1]) - 1::2]:
        rt = monte("BIGILUA_DB.theme = '%s'" % t); rt.execute(COMBAT + "PAD('PADLTRIGGER', true) AVANCE(.3) PAD('PADLTRIGGER', false) " + CALME + "OpenAllBags() AVANCE(.6) TAPE('PADDRIGHT') NS.Fenetre('manette') AVANCE(.6)")
        ok("thème " + t, erreurs(rt))
        # Toutes les images posées, visibles ou non : une image absente donne un carré vert en jeu.
        noms = set(rt.execute("local v, l = {}, {} local function va(f) if type(f.texture) == 'string' and f.texture:find('BIGILUA') then v[f.texture] = true end for _, e in ipairs(f.enfants or {}) do va(e) end end va(UIParent) for k in pairs(v) do l[#l + 1] = k end return table.concat(l, '|')").split("|"))
        D = pathlib.Path(__file__).resolve().parents[1] / "addon/BIGILUA"
        manque = [n for n in noms if not any((D / (n.replace("\\", "/").split("BIGILUA/", 1)[1] + e)).exists() for e in ("", ".tga", ".png", ".blp", ".jpg"))]
        ok("thème %s : %d images présentes" % (t, len(noms)), len(noms) > 40 and not manque or str(sorted(manque)[:6]))
sys.exit(1 if ko else 0)
