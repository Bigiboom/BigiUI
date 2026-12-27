# Carte, compteur, historique des messages, bouton de la minicarte. Même usage que test_addon.py, dont il reprend l'amorce.
import pathlib
exec((pathlib.Path(__file__).resolve().parent / "test_addon.py").read_text(encoding="utf-8").split("# --- fin de l'amorce")[0])
rt.execute("""if NS.fenetre then NS.fenetre:Hide() end V = NS.VueCarte C = NS.fenetres.carte
function ROULE(n) for i = 1, math.abs(n) do V.cadre.scripts.OnMouseWheel(V.cadre, n > 0 and 1 or -1) AVANCE(.1) end AVANCE(1) end
function VUS(k) local n = 0 for _, f in ipairs(CADRES) do if f.shown and VISIBLE(f) and k(f) then n = n + 1 end end return n end""")
# --- Carte
ok("carte : la touche M ouvre le petit format", "LIAISONS.TOGGLEWORLDMAP = 'M' NS.Raccourcis(BIGILUATete) if TOUCHES.M ~= 'BIGILUAOuvre_TOGGLEWORLDMAP' then return tostring(TOUCHES.M) end BIGILUAOuvre_TOGGLEWORLDMAP.scripts.OnClick() AVANCE(2) return NS.CartePetite.shown and not C.temoin.shown and V.suit")
# Chaque tuile du ciel doit tomber sur son morceau de monde, sur les deux continents : leurs échelles diffèrent.
SOL_JUSTE = """local vu, pire, ou_ = {}, 0, 'aucune tuile' local S = 1600 / 3
for c, lieux in pairs({ [0] = { { 2250, 250 }, { -9450, 60 }, { -14300, 500 } }, [1] = { { 9900, 2500 }, { -600, -4300 }, { -7100, -3800 } } }) do
  local rang = {} for k, id in pairs(NS.CarteSol[c]) do rang[id] = k end
  for _, l in ipairs(lieux) do
    local mx, my = V.Metres(c, l[1], l[2]) V.suit = false V.Va(mx, my, 60) AVANCE(2.5)
    for _, f in ipairs(CADRES) do local k = f.shown and type(f.texture) == 'number' and f.w > 200 and rang[f.texture]
      if k and VISIBLE(f) then
        local x, y = (k - k % 64) / 64, k % 64
        local cx, cy = V.couches.sol:GetCenter()
        for d = 0, 1 do
          local a, b = V.Metres(c, (32 - y - d) * S, (32 - x - d) * S)
          local gx = (d == 0 and f:GetLeft() or f:GetRight()) - cx local gy = cy - (d == 0 and f:GetTop() or f:GetBottom())
          local e = math.max(math.abs(gx - (a - V.cx) * V.e), math.abs(gy - (b - V.cy) * V.e)) / V.e / V.unite
          vu[c] = (vu[c] or 0) + 1 if e > pire then pire, ou_ = e, c .. ' ' .. l[1] .. ' : ' .. math.floor(e) .. ' m' end
        end
      end
    end
  end
end
V.Suis() AVANCE(1) return (vu[0] or 0) > 8 and (vu[1] or 0) > 8 and pire < 2 or ou_ .. ' vues ' .. tostring(vu[0]) .. ' ' .. tostring(vu[1])"""
ok("carte : la vue du ciel est au bon endroit sur les deux continents", SOL_JUSTE)
ok("carte : le petit format laisse jouer", "for _, n in ipairs(UISpecialFrames) do if n == 'BIGILUACarte' then return 'Échap la ferme' end end if NS.Occupe() then return 'occupé' end return rawget(NS.CartePetite, 'clav') == nil")
ok("carte : centrée sur le personnage", "return math.abs(V.cx - V.mx) < .01 and V.nomCentre == 'Mont Hyjal' or V.nomCentre")
image("c-petite")
ok("carte : aucune couche ne partage son niveau avec les dessins d'une autre", "for _ = 1, 2 do for _, f in ipairs(V.feuilles) do for k, c in pairs(V.couches) do if c ~= f.parent and c:GetFrameLevel() == f:GetFrameLevel() then return k .. ' ' .. c:GetFrameLevel() end end end NS.CarteOuvre('grande') AVANCE(.5) if V.couches.moi:GetFrameLevel() >= 58 then return 'flanc' end NS.CarteOuvre('petite') AVANCE(.5) end return V.couches.sol:GetFrameLevel() > V.couches.pieces:GetFrameLevel() + 1")
ok("carte : à tout niveau de zoom, un seul dessin à la fois", "for z = 7, 14, .15 do V.be = z AVANCE(1.2) local o = V.couches.sol.shown and V.couches.sol.alpha or 0 if o > .01 and o < .99 then return z .. ' : ' .. o end end return true")
ok("carte : le relief prend le relais en quelques crans, dès le petit format", "local function tuiles() return VUS(function(f) return type(f.texture) == 'number' and f.w > 150 and math.abs(f.w - f.h) < f.w * .02 and f.w ~= 256 and f.parent.alpha > .99 end) end V.be = 8 AVANCE(1) local a = tuiles() ROULE(2) local b = tuiles() return a == 0 and b >= 2 or a .. ' ' .. b")
image("c-petite-relief"); rt.execute("V.be = 13 AVANCE(1)")
ok("carte : elle suit le personnage", "local x = V.cx JOUEUR[2] = .6 AVANCE(2) local r = V.cx < x and math.abs(V.cx - V.mx) < .02 JOUEUR[2] = .717 AVANCE(2) return r")
ok("carte : la molette zoome sans limite de zone", "local a = V.e ROULE(4) local b = V.e ROULE(-14) local c = V.e return b > a * 2 and c < a * .3 or a .. ' ' .. b .. ' ' .. c")
ok("carte : le point sous la souris ne bouge pas en zoomant", "V.suit = false V.Va(460, 300, 12) AVANCE(2) SOURIS = { V.cadre:GetLeft() * ECHELLE(V.cadre) + 100, V.cadre:GetBottom() * ECHELLE(V.cadre) + 80 } local x, y = V.Sous() ROULE(3) local a, b = V.Sous() return math.abs(a - x) < .05 and math.abs(b - y) < .05 or a - x")
ok("carte : bouton Grand format", "NS.CarteOuvre('grande') AVANCE(2) return C.temoin.shown and not NS.CartePetite.shown and V.cadre:GetWidth() > 1800")
rt.execute("V.Suis() V.be = 8 AVANCE(2)"); image("c-grande")
rt.execute("V.Va(330, 230, 7.5) AVANCE(2)"); image("c-region")
rt.execute("V.Va(501, 334, 0) AVANCE(2)"); image("c-monde")
ok("carte : le ciel prend le relais de près", "V.Suis() V.be = 60 AVANCE(2.5) return VUS(function(f) return type(f.texture) == 'number' and f.w > 300 and f.parent and math.abs(f.w - f.h) < f.w * .02 end) >= 4")
print("ciel : " + str(rt.eval("(function() local l = {} for _, f in ipairs(CADRES) do if f.shown and type(f.texture) == [[number]] and f.parent and math.abs(f.w - f.h) < f.w * .02 and f.w > 300 then l[#l+1] = f.texture end end return table.concat(l, [[ ]]) end)()"))) if __import__("os").environ.get("CIEL") else None
image("c-ciel")
ok("carte : les quêtes placées portent leur numéro", "V.Suis() V.be = 15 AVANCE(2) local n = {} for _, p in ipairs(V.pions) do if p.lettre then n[p.lettre] = (n[p.lettre] or 0) + 1 end end return n['1'] == 1 and n['?'] == 1 and n['!'] == 1 or tostring(n['1']) .. tostring(n['?']) .. tostring(n['!'])")
ok("carte : choisir une quête y mène", "local l = C.blocs for _, f in ipairs(CADRES) do if f.donnee and f.donnee.nom == 'Plumes pour Grull' and VISIBLE(f) then f.scripts.OnClick(f) break end end AVANCE(2.5) return SUIVI == 1 and not V.suit or tostring(SUIVI)")
image("c-quete")
ok("carte : clic droit pose un repère", "SOURIS = { 1300, 560 } V.cadre.scripts.OnMouseUp(V.cadre, 'RightButton') AVANCE(.5) for _, p in ipairs(V.pions) do if p.nom == 'Repère' then return REPERE ~= nil end end return 'absent'")
ok("carte : chercher une grotte, un donjon, une zone", """local e for _, f in ipairs(CADRES) do if f.genre == 'EditBox' and VISIBLE(f) then e = f end end
local r = {} for _, m in ipairs({ 'lame ardente', 'lamentations', 'reflet', 'zzz' }) do e:SetText(m) e.scripts.OnTextChanged(e) AVANCE(.3) local n = 0 for _, f in ipairs(CADRES) do if f.donnee and f.donnee.clic and f.shown and VISIBLE(f) then n = n + 1 end end r[#r + 1] = n end
e:SetText('lamentations') e.scripts.OnTextChanged(e) AVANCE(.5) return r[1] >= 1 and r[2] >= 1 and r[3] >= 1 and r[4] == 0 or table.concat(r, ' ')""")
image("c-recherche")
ok("carte : plan d'un donjon et retour", "V.Plan({ { 43, 'Cavernes des Lamentations', '', false, 15, 24 } }) AVANCE(1) local a = V.plan and V.nomCentre V.Plan() AVANCE(.5) return a == 'Cavernes des Lamentations' and V.plan == nil and V.nomCentre ~= a")
ok("carte : une quête choisie depuis un plan de donjon revient au monde", "NS.CarteOuvre('grande') AVANCE(1) for _, f in ipairs(CADRES) do if f.genre == 'EditBox' and VISIBLE(f) then f:SetText('') f.scripts.OnTextChanged(f) end end AVANCE(.5) V.Plan({ { 43, 'Cavernes des Lamentations', '', false, 15, 24 } }) AVANCE(1) if not V.plan then return 'plan absent' end local e for _, f in ipairs(CADRES) do if f.donnee and f.donnee.nom == 'Plumes pour Grull' and VISIBLE(f) then e = f break end end if not e then return 'aucune quête' end e.scripts.OnClick(e) AVANCE(1) local v = V.plan == nil V.Suis() return v")
ok("carte : plan quitté par le petit format, le grand n'en garde rien", "NS.CarteOuvre('grande') AVANCE(1) V.Plan({ { 43, 'A', 'Un', false, 15, 24 }, { 43, 'A', 'Deux', false, 15, 24 } }) AVANCE(1) local function n() local k = 0 for _, f in ipairs(CADRES) do if f.texte == 'Revenir à la carte' and VISIBLE(f) then k = k + 1 end end return k end local a = n() NS.CarteOuvre('petite') AVANCE(1) V.Plan() AVANCE(.5) NS.CarteOuvre('grande') AVANCE(1) local b = n() NS.CarteFerme() AVANCE(1) return a > 0 and b == 0 or a .. ' ' .. b")
ok("carte : en donjon, elle s'ouvre sur son plan", "NS.CarteFerme() AVANCE(1) DONJON, JOUEUR = 43, { 279, .5, .5 } local a = IsInInstance IsInInstance = function() return true end NS.CarteOuvre('petite') AVANCE(1) local n = V.nomCentre NS.CarteFerme() DONJON, IsInInstance, JOUEUR = nil, a, { 2482, .717, .487 } return n == 'Cavernes des Lamentations' or n")
ok("carte : île hors du continent", "JOUEUR = { 2521, .5, .5 } NS.CarteOuvre('petite') AVANCE(1) local n, x = V.nomCentre, V.mx NS.CarteFerme() JOUEUR = { 2482, .717, .487 } return n == 'Île de Zéphras' and x ~= nil or tostring(n)")
ok("carte : ouverte et refermée en plein combat", "COMBAT = true NS.CarteOuvre('petite') AVANCE(1) ROULE(3) NS.CarteOuvre('grande') AVANCE(1) NS.CarteFerme() AVANCE(1) COMBAT = false return not V.cadre.shown")
# --- Compteur
ok("compteur : le petit format affiche sept joueurs en combat", "NS.db.compteurMode = nil COMBAT = true CIBLE = true EV('PLAYER_REGEN_DISABLED') AVANCE(1.5) local n = 0 for _, f in ipairs(CADRES) do if f.donnee and f.j and f.v and f.shown and f.parent == NS.Compteur.petit then n = n + 1 end end return n == 7 and NS.Compteur.petit.alpha > .7 or n")
image("d-combat")
ok("compteur : aucun nombre à rallonge", "for _, f in ipairs(CADRES) do if f.genre == 'Texte' and f.shown and VISIBLE(f) and tostring(f.texte):find('%d[.,]%d%d%d%d') then return f.texte end end return true")
ok("caméra : recul maximal posé à la connexion, rendu si l'option est coupée", "local k = 'cameraDistanceMaxZoomFactor' local a = CVARS[k] NS.db.camera = false NS.Camera() local b = CVARS[k] NS.db.camera = true NS.Camera() return a == '4' and b == '1.9' and CVARS[k] == '4' or tostring(a)")
ok("compteur : détail en combat, le sien seulement", "RAPPELS = {} NS.Compteur.Ouvre() AVANCE(1) for _, r in ipairs(RAPPELS) do if not r:find('Player%-player') then return r end end return #RAPPELS > 0")
rt.execute("COMBAT = false EV('PLAYER_REGEN_ENABLED') NS.Compteur.Grand(true) AVANCE(1)")
ok("compteur : fenêtre complète après le combat", "local g = NS.fenetres.compteur return #g.joueurs.donnees == 8 and #g.d.liste.donnees == 5 and g.d.f[1].v.texte == '413 k' or g.d.f[1].v.texte")
image("d-detail")
ok("compteur : un autre joueur, puis ses cibles", "local g = NS.fenetres.compteur g.joueurs.rangs[2].scripts.OnClick(g.joueurs.rangs[2]) AVANCE(.5) local a = g.d.nom.texte g.d.onglets.Va(2) AVANCE(.5) local b = g.d.liste.donnees[1] g.d.onglets.Va(1) return a == 'Brakk Dur' and b and b.nom == 'Ragnaros' or a")
ok("compteur : la fiche suit le clic, en menace et par ennemi", "local g = NS.fenetres.compteur local mal for _, m in ipairs(g.modes.donnees) do if m.menace or m.ennemi then NS.Compteur.Mode(m) AVANCE(.3) for k = 1, math.min(3, #g.joueurs.donnees) do local b = g.joueurs.rangs[k] b.scripts.OnClick(b) AVANCE(.3) if g.d.nom.texte ~= b.donnee.name then mal = m.nom .. ' : ' .. tostring(g.d.nom.texte) end end end end return mal or true")
ok("compteur : chaque mesure s'affiche", "local g = NS.fenetres.compteur for i, m in ipairs(g.modes.donnees) do NS.Compteur.Mode(m) AVANCE(.3) if #g.joueurs.donnees == 0 then return m.nom end if #g.d.liste.donnees == 0 and not m.menace then return 'détail ' .. m.nom end end return true")
rt.execute("for _, m in ipairs(NS.fenetres.compteur.modes.donnees) do if m.cle == 'morts' then NS.Compteur.Mode(m) end end AVANCE(1)"); image("d-morts")
ok("compteur : menace triée, celui qui tient la cible en tête", "GROUPE = GROUPE or { party1 = { 'Brakk Dur', 4000 }, party2 = { 'Sylwen', 4000 } } for _, m in ipairs(NS.fenetres.compteur.modes.donnees) do if m.cle == 'menace' then NS.Compteur.Mode(m) end end AVANCE(1) local l = NS.fenetres.compteur.joueurs.donnees return #l == 3 and l[1].tient and l[2].isLocalPlayer or #l")
image("d-menace")
ok("compteur : la menace en combat, sans la lire", "COMBAT = true AVANCE(1.2) COMBAT = false return true")
ok("compteur : envoi au groupe", "NS.Compteur.Mode(NS.fenetres.compteur.modes.donnees[1]) local n, l = C_ChatInfo.SendChatMessage, {} C_ChatInfo.SendChatMessage = function(m) l[#l + 1] = m end NS.Compteur.Annonce() C_ChatInfo.SendChatMessage = n return #l == 6 and l[2]:find('1. Elyan : 413 k', 1, true) ~= nil or tostring(l[2])")
ok("compteur : remise à zéro et liste vide", "local z = NS.fenetres.compteur.zero z.scripts.OnClick(z) AVANCE(1) if REMIS then return 'dès le premier clic' end VIDE_COMPTEUR = true z.scripts.OnClick(z) AVANCE(1) VIDE_COMPTEUR = nil return REMIS and NS.fenetres.compteur.rien.texte ~= ''")
rt.execute("NS.Compteur.Bascule() GROUPE = nil AVANCE(1)")
# --- Historique
rt.execute("""GetNormalizedRealmName = function() return "" end local t = time() local l = {} for i = 1, 200 do l[i] = '{type=1,inbound=' .. tostring(i % 3 ~= 0) .. ',msg="Message ' .. i .. ' pour le donjon",time=' .. (t - (200 - i) * 5000) .. ',from="x"}' end
MESSAGES_WIM = { [""] = { Elyan = { convos = { ["Rokhan Vent"] = "return {info={class='HUNTER'}," .. table.concat(l, ",") .. "}", ["Brume#1234"] = "return {info={},{type=1,inbound=true,msg='Salut',time=" .. (t - 90000) .. "}}", ["Général"] = "return {{type=2,msg='canal',time=" .. t .. "}}", ["Piège"] = "PIEGE = true return {}" } } } }""")
ok("historique : les conversations de WIM sont reprises", """WIM3_HistoryArchive = MESSAGES_WIM local m for _, x in ipairs(NS.modules) do if x[1] == 'messages' then m = x[2] end end m()
local a = BIGILUA_DB.messages['rokhan vent'] return a and #a.l == 200 and a.code == 'HUNTER' and a.l[3].m == 1 and BIGILUA_DB.messages['bn:Brume#1234'].bnet and not BIGILUA_DB.messages['général'] and PIEGE == nil and WIM3_HistoryArchive == nil or a and #a.l""")
ok("historique : une seconde lecture n'ajoute rien", "WIM3_HistoryArchive = MESSAGES_WIM for _, x in ipairs(NS.modules) do if x[1] == 'messages' then x[2]() end end return #BIGILUA_DB.messages['rokhan vent'].l == 200")
ok("historique : la fenêtre liste, lit et remonte le temps", "for _, x in ipairs(NS.modules) do if x[1] == 'historique' then x[2]() end end local M = NS.Messages M.Historique('rokhan vent') AVANCE(1) local f = NS.fenetres.historique local a = f.zone.max f.zone.y, f.zone.but = 0, 0 f.zone.scripts.OnMouseWheel(f.zone, 1) AVANCE(.5) return a > 100 and f.zone.max > a * 1.5 and f.nom.texte == 'Rokhan Vent' or a")
rt.execute("NS.Messages.Historique('rokhan vent') NS.fenetres.historique.o.maj(NS.fenetres.historique, true) AVANCE(1)"); image("h-historique")
ok("historique : une vieille conversation s'ouvre en fenêtre et se remonte", "local w = NS.Messages.Ouvre('rokhan vent', true) AVANCE(1) local a = w.nb for i = 1, 60 do w.fils_.scripts.OnMouseWheel(w.fils_, 1) end local b = w.nb w.Ferme() NS.fenetres.historique.temoin:Hide() AVANCE(1) return a == 60 and b >= 120 or b")
# --- Bouton de la minicarte
ok("bouton : il déploie les outils et se replie", "BIGILUALanceur:Hide() for _, x in ipairs(NS.modules) do if x[1] == 'lanceur' then x[2]() end end AVANCE(1.2) for _, f in ipairs(CADRES) do if f.outil == nil and f.i and f.i.texture and tostring(f.i.texture):find('grille') and VISIBLE(f) and not TETE then TETE = f end end TETE.scripts.OnEnter(TETE) TETE.survol = true AVANCE(1) local n = VUS(function(f) return f.outil end) return n == 9 or n")
image("l-ouvert")
rt.execute("NS.Fenetre('roue') AVANCE(1)"); image("r-reglages"); rt.execute("NS.fenetre:Hide() AVANCE(1)")
ok("bouton : les autres addons sont là", "NS.AutresAddons() AVANCE(.3) for _, f in ipairs(CADRES) do if f.t and type(f.t) == 'table' and f.t.texte == 'BigiTools' and VISIBLE(f) then f.scripts.OnClick(f, 'LeftButton') end end TETE.survol = false AVANCE(8) return AUTRE and VUS(function(f) return f.outil end) == 0")
ok("la minicarte n'a pas bougé", "return Minimap.echelle == 1 and #Minimap.points == 1 and Minimap.w == 198")
ok("aucune erreur dans le journal", "for _, l in ipairs(BIGILUA_DB.journal) do if l:find('ERREUR') then return l end end return true")
rt.execute("NS.CarteOuvre('petite') AVANCE(1)"); t = time.perf_counter(); rt.execute("for i = 1, 20 do V.cadre.scripts.OnMouseWheel(V.cadre, i % 2 == 0 and 1 or -1) AVANCE(.1) end"); print("carte en mouvement : %.2f ms par image" % ((time.perf_counter() - t) / 120 * 1000))
with tempfile.TemporaryDirectory() as t:
    ps = []
    for k in range(4): f = pathlib.Path(t) / str(k); f.write_bytes(pickle.dumps(TIRAGES[k::4])); ps.append(subprocess.Popen([sys.executable, "-B", str(P / "tests/dessin.py"), str(f)]))
    ko += sum(p.wait() for p in ps)
sys.exit(1 if ko else 0)
