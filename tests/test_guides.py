# Guides embarqués : catalogue, choix, suivi, métiers, page et panneau. Même usage que test_confort.py, dont il reprend l'amorce.
# Les guides sont les vrais (addon/BIGILUA/Guides) ; seule la décompression, faite par le jeu, est refaite ici.
import pathlib, zlib, sys
ici = pathlib.Path(__file__).resolve().parent
avant = (ici / "test_confort.py").read_text(encoding="utf-8").split("# --- La roue")[0].replace("__file__", "str(ici / 'test_confort.py')")
exec(avant)
from lupa import lua51 as _l
DOS = ici.parent / "addon/BIGILUA/Guides"
brut = _l.LuaRuntime(encoding="latin-1", unpack_returned_tuples=True)
fichiers = [l.strip()[7:] for l in (P / "addon/BIGILUA/BIGILUA.toc").read_text(encoding="utf-8").splitlines() if l.startswith("Guides\\")]
for f in fichiers:
    if f != "Moteur.lua": brut.eval("function(s, n) assert(loadstring(s, n))() end")((DOS / f).read_bytes().decode("latin-1"), "@" + f)
g = brut.globals().BIGILUA_Guides
clair = lambda s: zlib.decompress(s.encode("latin-1")).decode("utf-8")
rt.globals().TEXTES = rt.table_from({k: clair(v) for k, v in g.g.items()})
rt.globals().TEXTES_LISTE, rt.globals().TEXTES_RESEAU = clair(g.liste), clair(g.transports)
rt.globals().MOTEUR = (DOS / "Moteur.lua").read_text(encoding="utf-8")
rt.execute("""
Enum.CompressionMethod = Enum.CompressionMethod or { Zlib = 1 }
C_EncodingUtil = { DecompressString = function(s) return s end }
POSE = function() BIGILUA_Guides = { format = 1, g = TEXTES, liste = TEXTES_LISTE, transports = TEXTES_RESEAU } assert(loadstring(MOTEUR, '@Moteur.lua'))() end
FINIES, PRISES, OBJETS, NIVEAU, LIEN = {}, {}, {}, 1, 'Nulle part'
function UnitLevel() return NIVEAU end function UnitRace() return RACE_L or 'Orc', RACE or 'Orc' end function UnitFactionGroup() return CAMP or 'Horde' end function UnitClass() return 'Guerrier', CLASSE or 'WARRIOR' end
function GetBindLocation() return LIEN end
C_QuestLog.IsQuestFlaggedCompleted = function(q) return FINIES[q] or false end
C_QuestLog.IsOnQuest = function(q) return PRISES[q] ~= nil end
C_QuestLog.IsComplete = function(q) return PRISES[q] == 2 end
C_QuestLog.GetQuestObjectives = function(q) return PRISES[q] and { { text = 'Objectif : 0/8', finished = PRISES[q] == 2, numFulfilled = PRISES[q] == 2 and 8 or 0, numRequired = 8 } } or {} end
C_Item.GetItemCount = function(id) return OBJETS[id] or 0 end
MOI_ = { -600, -4250 } function UnitPosition() if DONJON then return nil end return MOI_[1], MOI_[2], 0, CONTINENT or 1 end
G = NS.Guides
VUE_ = function(f) while f do if not f.shown or f.alpha == 0 then return false end f = f.parent end return true end
TEXTE = function(motif) for _, f in ipairs(CADRES) do if f.genre == 'Texte' and f.texte and tostring(f.texte):gsub('\\194\\160', ' '):find(motif, 1, true) and VUE_(f) then return f end end end
""")

rt.execute("AVANCE(8) for _, b in ipairs(CADRES) do if type(b.t) == 'table' and b.t.texte == 'Garder cette disposition' then b.scripts.OnClick(b, 'LeftButton') end end AVANCE(1)")

# --- Catalogue
ok("guides illisibles : la page le dit", "BIGILUA_Guides = nil NS.PageGuides() AVANCE(1) local a = NS.fenetres.guides.absent.shown NS.fenetres.guides.temoin:Hide() AVANCE(.5) POSE() return a")
ok("le catalogue s'ouvre, trié pour ce personnage", "if not G.Charge() then return 'pas chargé' end for _, c in ipairs(G.Liste()) do if c.f == 'A' then return c.id end end return #G.Liste() > 250 or #G.Liste()")
ok("niveau 1 : la zone de départ de la race passe en tête", "local s = G.Suggestions() return s[1] and s[1].t:find('Durotar') ~= nil or tostring(s[1] and s[1].t)")
ok("tous les guides de ce personnage s'ouvrent, avec des étapes et des textes", """local n = 0 for _, c in ipairs(G.Liste()) do local p = G.Ouvre(c.id) if not p or #p.steps == 0 then return c.id end for _, s in ipairs(p.steps) do local t = G.Texte(s) if type(t) ~= 'string' or t == '' then return c.id .. ' ' .. s.i end end n = n + 1 end return n > 250""")
ok("suites : chaque guide suivant existe pour ce personnage", "for _, c in ipairs(G.Liste()) do local p = G.Ouvre(c.id) if p.nx and not (G.Fiche(p.nx) and G.Fiche(p.nx).ici) then return c.id .. ' -> ' .. p.nx end end return true")

# --- Suivi
rt.execute("DEBUT = G.Suggestions()[1].id")
ok("suivre un guide : une étape, un texte, une destination", "G.Suit(DEBUT) G.Lis() local e, b = G.Etat(), G.But() return e and e.i and e.lines[1].text ~= '' and b and b.c == 1 or tostring(e and e.lines[1].text) .. ' ' .. tostring(b)")
rt.execute("AVANCE(2)")
ok("le panneau montre l'étape, la boussole et la distance", "return NS.cadreGuide.shown and VUE_(NS.cadreGuide) and TEXTE(G.Etat().lines[1].text) ~= nil and (TEXTE(' m') ~= nil or TEXTE('Sur place') ~= nil)")
image("guide-panneau")
ok("la traînée et la carte prennent la même destination", "local b, but = G.But(), nil AVANCE(1) but = NS.traineeEtat() return but and but.x == b.x and but.y == b.y or tostring(but and but.x)")
ok("fantôme : le corps passe avant l'étape, puis l'étape revient", """C_DeathInfo = { GetCorpseMapPosition = function() return { x = .5, y = .5, GetXY = function() return .5, .5 end } end }
  local w = C_Map.GetWorldPosFromMapPos C_Map.GetWorldPosFromMapPos = function() return 1, { x = -900, y = -4000, GetXY = function() return -900, -4000 end } end
  local avant = G.But().x UnitIsGhost = function() return true end G.Lis() AVANCE(1) local b, _, v = G.But() local vu = TEXTE('Votre corps') ~= nil
  UnitIsGhost = function() return false end G.Lis() AVANCE(1) C_Map.GetWorldPosFromMapPos = w return b.mort and b.x == -900 and vu and G.But().x == avant or tostring(b.x) .. tostring(vu) .. tostring(G.But() and G.But().x)""")
ok("prendre la quête fait avancer", """local e = G.Etat() local st for _, s in ipairs(G.Plan().steps) do if s.i == e.i then st = s end end local i = e.i
  for _, a in ipairs(st.a or {}) do if a.t == 'accept' then PRISES[a.q] = 1 end end EV('QUEST_ACCEPTED', 1) AVANCE(1.5) return G.Etat().i ~= i or e.lines[1].text""")
ok("« Fait » passe à la suite, « Retour » y revient", "local a = G.Etat().i G.Fait() local b = G.Etat().i G.Retour() return b ~= a and G.Etat().i == a or a .. ' ' .. b .. ' ' .. G.Etat().i")
ok("commencer à une étape laissée en route : elle redevient à faire", "local p = G.Plan() local v = p.steps[30].i G.Aller(p.id, v) local r = NS.Guides_ or BIGILUA_DB.guides[NS.CleProfil()].guideRuns[p.id] r.behind['s' .. v] = 1 G.Aller(p.id, v) local ok_ = next(r.behind) == nil G.Recommence(p.id) return ok_")
ok("commencer à une étape choisie, puis reprendre à zéro", "local p = G.Plan() local v = p.steps[30].i G.Aller(p.id, v) local a = G.Etat().i G.Recommence(p.id) return a >= v and a < v + 12 and G.Etat().i < v or a .. ' ' .. v .. ' ' .. G.Etat().i")
ok("un joueur simulé va au bout du guide, puis le suivant s'enchaîne", """
  G.Recommence(DEBUT) local vus, dernier = 0, nil
  for tour = 1, 1500 do
    if G.Plan().id ~= DEBUT then return vus > 20 and G.Plan().id == dernier or vus .. ' ' .. tostring(dernier) end
    dernier = G.Plan().nx
    local e, st = G.Etat(), nil
    for _, s in ipairs(G.Plan().steps) do if s.i == e.i then st = s end end
    if e.finished then return 'fini sans suite' end
    vus = vus + 1
    if e.target then MOI_[1], MOI_[2], CONTINENT = e.target.X, e.target.Y, e.target.c end
    for _, a in ipairs(st.a or {}) do
      if a.t == 'accept' then PRISES[a.q] = 1 elseif a.t == 'complete' then PRISES[a.q] = 2 elseif a.t == 'turnin' then PRISES[a.q] = nil FINIES[a.q] = true elseif a.t == 'xp' then NIVEAU = math.max(NIVEAU, (a.l or 1) + 1) elseif a.it then OBJETS[a.it] = a.n or 1 end
    end
    G.Lis() if G.Etat().i == e.i and not G.Etat().finished and G.Plan().id == DEBUT then G.Fait() end
  end return 'bloqué à ' .. tostring(G.Etat().i) .. ' ' .. G.Etat().lines[1].text""")
ok("donjon : la position manque, l'étape reste", "DONJON = true G.Lis() AVANCE(1) local e = G.Etat() DONJON = nil return e ~= nil and G.But() == nil")
ok("en combat, le panneau s'efface sans disparaître", "COMBAT = true AVANCE(2) local a = NS.cadreGuide.alpha COMBAT = false AVANCE(2) return a > .3 and a < .6 and NS.cadreGuide.alpha > .9 or a")
ok("une demande du jeu par-dessus le guide : il s'efface, puis revient", """local f, p = NS.cadreGuide, CreateFrame('Frame', 'StaticPopup1', UIParent) AVANCE(1) local avant = f.shown p:SetSize(320, 120) p:SetPoint('TOP', 0, -135) p:Show() AVANCE(1) local a = avant and NS.Couvert(f) and not f.shown
p:Hide() AVANCE(1) return a and f.shown and f.alpha > .9 or tostring(a) .. ' ' .. tostring(f.alpha)""")
ok("rechargement : le guide reprend où il était", "local id = BIGILUA_DB.guides[NS.CleProfil()].guideCurrent return id == G.Plan().id")
ok("autre continent : un transport est proposé", """CONTINENT, MOI_[1], MOI_[2] = 0, 1600, 240 LIEN = 'Nulle part' G.Lis() local _, v = G.But() local e = G.Etat() CONTINENT = 1 return e.target == nil or e.target.c == 0 or v and v.text and v.text ~= '' or 'rien proposé'""")
ok("aucun vol inconnu n'est proposé", "local n = 0 for _, e in ipairs({ 1 }) do n = n + 1 end CONTINENT = 1 MOI_[1], MOI_[2] = 1600, -4400 G.Lis() local _, v = G.But() return not (v and v.fly)")
ok("BigiTools s'efface pendant un guide de BigiUI", "local a = BigiUI.GuideActif() local ok = BigiUI.Trace('bigitools', { c = 1, pts = { { 0, 0 }, { 1, 1 } } }) return a and ok and NS.TraceBigiTools() == nil")

# --- Page
rt.execute("AVANCE(1) NS.PageGuides() AVANCE(1.5)")
ok("page : le guide suivi est ouvert, l'étape en cours marquée", "local f = NS.fenetres.guides for _, d in ipairs(f.etapes.donnees) do if d.ici then return f.temoin.shown and f.liste.shown and f.sommaire.shown and f.suivre.t.texte == 'Arrêter ce guide' end end return 'pas d étape en cours'")
image("guide-page")
ok("page : chaque catégorie s'ouvre et se remplit", "local f = NS.fenetres.guides for k, r in ipairs(f.sommaire.rangs) do if r.donnee then r.scripts.OnClick(r) AVANCE(.3) if #f.liste.donnees == 0 then return r.donnee.nom end end end return #f.sommaire.donnees >= 9 or #f.sommaire.donnees")
ok("page : la recherche ignore les accents et traverse les catégories", "local f = NS.fenetres.guides f.champ.texte = 'depecage' f.champ.scripts.OnTextChanged(f.champ) local n = #f.liste.donnees f.champ.texte = '' f.champ.scripts.OnTextChanged(f.champ) return n > 0 or n")
ok("métiers : achats calculés, moins ce qui est en sac", """local id = 'ps-professions-alchemy' OBJETS = {} local p = G.Ouvre(id) local l = G.Achats(p, 300) local x = l[1] OBJETS[x.id] = 3 local m = G.Achats(p, 300) OBJETS = {}
  local court = G.Achats(p, 75) return #l > 5 and m[1].id == x.id and m[1].n == x.n - 3 and #court < #l or #l .. ' ' .. #court""")
rt.execute("NS.PageGuides() AVANCE(1) NS.PageGuides('metier') AVANCE(.5) F = NS.fenetres.guides for _, r in ipairs(F.liste.rangs) do if r.donnee and r.donnee.c and r.donnee.c.id == 'ps-professions-alchemy' then r.scripts.OnClick(r) end end AVANCE(.5) F.vues.Va(2) AVANCE(1)")
ok("métiers : la page montre les achats et le niveau visé", "return F.achats.shown and #F.achats.donnees > 5 and F.cible.shown or tostring(F.achats.shown) .. #F.achats.donnees")
image("guide-metier")
ok("métiers : viser 75 raccourcit la liste et le guide", "local a = #F.achats.donnees F.cible.Va(1) AVANCE(.5) local b = #F.achats.donnees G.Suit('ps-professions-alchemy') local n = #G.Plan().steps G.MetCible('ps-professions-alchemy', 300) return b < a and n < #G.Plan().steps or a .. ' ' .. b .. ' ' .. n")
ok("métiers : le niveau visé raccourcit la liste même sans suivre", "local id = 'ps-professions-alchemy' G.Arrete() G.MetCible(id, 300) local a = #G.Ouvre(id).steps G.MetCible(id, 75) local b = #G.Ouvre(id).steps G.MetCible(id, 300) return b < a and #G.Ouvre(id).steps == a or a .. ' ' .. b")
ok("écran de chargement sans entrée en jeu : le guide repart", "G.Suit(DEBUT) G.Lis() EV('LOADING_SCREEN_ENABLED') AVANCE(1) local a = G.Etat().i G.Fait() local fige = G.Etat().i == a EV('LOADING_SCREEN_DISABLED') AVANCE(4) return fige and G.Etat().i ~= a or tostring(fige) .. a .. ' ' .. G.Etat().i")
ok("guide aux étapes changées : l'ancienne avancée est oubliée", "local s = BIGILUA_DB.guides[NS.CleProfil()] G.Arrete() s.guideRuns['ps-professions-cooking'] = { done = { s1 = true } } s.formes['ps-professions-cooking'] = 'autre' G.Ouvre('ps-professions-cooking') return s.guideRuns['ps-professions-cooking'] == nil")
ok("au pied d'une tour, la distance suit la rampe au lieu d'annoncer l'arrivée", """local avant, X, Y = BigiToolsNav, MOI_[1], MOI_[2] local but = { c = CONTINENT, x = X + 2, y = Y, r = 8, pts = { { X, Y, 10 }, { X + 40, Y, 20 }, { X + 40, Y + 40, 30 }, { X + 2, Y, 45 } } }
local z BigiToolsNav = { etage = function() return z end }
z = 10 local _, _, bas = G.Cap(but) z = 45 local _, _, haut = G.Cap(but) z = nil local _, _, sans = G.Cap(but) BigiToolsNav = avant
return bas and bas > 100 and haut < 3 and sans < 3 or tostring(bas) .. ' ' .. tostring(haut) .. ' ' .. tostring(sans)""")
ok("arrêter le guide vide l'écran et la carte", "F.temoin:Hide() G.Arrete() AVANCE(2) return not NS.cadreGuide.shown and G.But() == nil and BIGILUA_DB.guides[NS.CleProfil()].guideCurrent == nil")
# --- Guide choisi dans l'application
rt.execute("""STEPS_, DB_, FINI_, GUIDE_ = BigiToolsSteps, BigiToolsDB, BigiToolsGuideFini, BigiToolsGuide
APPLI, FINI = nil, false BigiToolsDB = { chars = {} } BigiToolsSteps = { Plan = function() return APPLI end } BigiToolsGuideFini = function() return FINI end
ID_ = 'h--6-10-durotar' COURANT = function() return BIGILUA_DB.guides[NS.CleProfil()].guideCurrent end RECHARGE = function() EV('PLAYER_ENTERING_WORLD') AVANCE(5) end""")
ok("addon BigiTools présent sans guide choisi : le guide d'ici se suit", "G.Suit(ID_) AVANCE(1) return G.Actif() and COURANT() == ID_ and NS.cadreGuide.shown")
ok("guide choisi dans BigiTools : il prend la place du guide d'ici, dont l'avancée reste", "local s = BIGILUA_DB.guides[NS.CleProfil()] G.Fait() local n = 0 for _ in pairs(s.guideRuns[ID_].done) do n = n + 1 end APPLI = { id = 'x', title = 'Guide choisi' } AVANCE(2) local m = 0 for _ in pairs(s.guideRuns[ID_].done) do m = m + 1 end return not G.Actif() and COURANT() == nil and not BigiUI.GuideActif() and not NS.cadreGuide.shown and n > 0 and m == n or n .. ' ' .. m")
ok("guide choisi dans BigiTools : rien d'ici ne repart au /reload", "BIGILUA_DB.guides[NS.CleProfil()].guideCurrent = ID_ RECHARGE() return not G.Actif() and COURANT() == nil")
ok("guide choisi dans BigiTools : la page le nomme et retire ses boutons", "NS.PageGuides(ID_) AVANCE(1) local f = NS.fenetres.guides local r = f.appli.shown and f.appli.texte:find('Guide choisi', 1, true) and not f.actions.shown G.Suit(ID_) return r and not G.Actif() or tostring(f.appli.texte)")
image("g-appli")
ok("guide de BigiTools éteint dans ses options : ceux d'ici reviennent", "BigiToolsDB.noGuide = true local r = G.Suit(ID_) AVANCE(2) local a = r and G.Actif() BigiToolsDB.noGuide = nil AVANCE(2) return a and not G.Actif()")
ok("guide de BigiTools terminé : un guide d'ici se choisit et reste, même au /reload", "FINI = true local r = G.Suit(ID_) FINI = false AVANCE(2) local a = G.Actif() RECHARGE() return r and a and G.Actif() and COURANT() == ID_")
ok("guide de BigiTools terminé et éteint, puis rallumé : le guide d'ici reste", "G.Arrete() BigiToolsDB.noGuide, FINI = true, true G.Suit(ID_) FINI = false AVANCE(1) BigiToolsDB.noGuide = nil AVANCE(2) return G.Actif()")
ok("guide de BigiTools repris après l'arrêt de celui d'ici : il repasse devant", "G.Arrete() local r = G.Suit(ID_) FINI = true G.Suit(ID_) FINI = false return r == false and G.Actif()")
ok("nouveau guide choisi dans BigiTools ensuite : il repasse devant", "APPLI = { id = 'y', title = 'Suivant' } AVANCE(1) return not G.Actif() and TEXTE('Guide suivi dans BigiTools : Suivant') ~= nil")
ok("sans BigiTools : les guides d'ici se suivent et reprennent au /reload", "BigiToolsSteps, BigiToolsDB, BigiToolsGuideFini = nil, nil, nil G.Suit(ID_) AVANCE(1) RECHARGE() local r = G.Actif() and COURANT() == ID_ NS.fenetres.guides.temoin:Hide() NS.PageGuides(ID_) AVANCE(1) local f = NS.fenetres.guides return r and f.actions.shown and not f.appli.shown")
rt.execute("NS.fenetres.guides.temoin:Hide() G.Arrete() AVANCE(1) BigiToolsSteps, BigiToolsDB, BigiToolsGuideFini = STEPS_, DB_, FINI_")
ok("aucune erreur", "for _, l in ipairs(BIGILUA_DB.journal) do if l:find('ERREUR') or l:find('BLOQU') then return l end end return true")
if TIRAGES:
    with tempfile.TemporaryDirectory() as t:
        f = pathlib.Path(t) / "0"; f.write_bytes(pickle.dumps(TIRAGES)); subprocess.run([sys.executable, "-B", str(P / "tests/dessin.py"), str(f)])
sys.exit(1 if ko else 0)
