# BIGILUA et le vrai BigiTools dans le même simulateur. Même usage que test_addon.py, avec en plus le dossier de l'addon BigiTools
# dans BIGITOOLS_ADDON (par défaut : le dépôt voisin). Rien n'y est écrit.
import os, pathlib
ici = pathlib.Path(__file__).resolve().parent
BT = pathlib.Path(os.environ.get("BIGITOOLS_ADDON", ici.parents[1] / "BigiTools/addon/BigiTools"))
amorce = (ici / "test_addon.py").read_text(encoding="utf-8").split("# --- fin de l'amorce")[0]
avant, apres = amorce.split('rt.execute("NS = {}")')
exec(avant)
rt.execute((ici / "simule_bigitools.lua").read_text(encoding="utf-8"))
charges = [l.strip() for l in (BT / "BigiTools.toc").read_text(encoding="utf-8").splitlines() if l.strip().endswith(".lua")]
for f in charges:
    try: rt.eval("function(s, n) assert(loadstring(s, n))('BigiTools', {}) end")((BT / f).read_text(encoding="utf-8"), "@BigiTools/" + f)
    except Exception as e: print("CHARGE", f, str(e)[:300])
rt.execute("EV('ADDON_LOADED', 'BigiTools')")
exec('rt.execute("NS = {}")' + apres)
tirage = image
def image(nom): # les textes nés d'une police du jeu n'ont pas de taille dans le simulateur
    rt.execute("POLICES()"); tirage(nom)
rt.execute("V = NS.VueCarte NS.fenetre = NS.fenetre if NS.fenetre then NS.fenetre:Hide() end")
rt.execute("""POLICES = function() for _, f in ipairs(CADRES) do if f.genre == "Texte" and not f.taille then f.taille = 13 end end end
MENU = function(t) for _, x in ipairs(NS.MenuBigiTools() or {}) do if x.text == t then return x end end error('absent du menu : ' .. t) end
TRACES = function() local n = 0 for _, f in ipairs(CADRES) do if f.genre == 'Ligne' and f.shown and f.parent == V.couches.trace then n = n + 1 end end return n end
POINTS = function() local n = 0 for _, f in ipairs(CADRES) do if f.genre == 'Texture' and f.shown and f.parent == V.couches.trace and tostring(f.texture):find('rond') then n = n + 1 end end return n end
CHEMIN = {} for i = 0, 60 do CHEMIN[i + 1] = { 5177 - i * 7 + math.sin(i / 5) * 60, -3412 + i * 14 } end
GIBIER = {} for i = 0, 11 do GIBIER[#GIBIER + 1] = 4757 + math.cos(i) * (30 + i * 5) GIBIER[#GIBIER + 1] = -2572 + math.sin(i) * (30 + i * 5) end""")
ok("les fichiers de BigiTools se chargent", "return BigiToolsRing and BigiToolsGuide and BigiToolsOptions and BigiToolsRadar and BigiToolsTips and BigiToolsLive and BigiTools_Screen and BigiToolsScreenButton and true")
ok("collecte : aucune erreur à la connexion", "local e = BigiToolsDB.errors or {} for k, v in pairs(e) do return k .. ' ' .. tostring(v.err) end return not BigiToolsDB.guideError or BigiToolsDB.guideError.err")
ok("collecte : ses évènements arrivent encore quand les écrans BIGILUA sont ouverts", """BigiToolsDB.seen = {}
for _, e in ipairs({ 'MAIL_SHOW', 'MAIL_CLOSED', 'BANKFRAME_OPENED', 'BANKFRAME_CLOSED', 'TRADE_SKILL_SHOW', 'TRADE_SKILL_CLOSE', 'QUEST_ACCEPTED', 'QUEST_TURNED_IN', 'TAXIMAP_OPENED' }) do EV(e, 1) AVANCE(.2) if not BigiToolsDB.seen[e] then return e end end
for k, v in pairs(BigiToolsDB.errors or {}) do return k .. ' ' .. tostring(v.err) end return true""")
ok("menu : toutes les fonctions sont là, sans commande", "local l = {} for _, x in ipairs(NS.MenuBigiTools()) do l[#l + 1] = x.text end return #l == 15 or table.concat(l, ', ')")
ok("menu : chaque réglage s'allume et s'éteint", "for _, x in ipairs(NS.MenuBigiTools()) do if x.coche then local a = not not x.coche() x.func() local b = not not x.coche() x.func() if a == b or a ~= (not not x.coche()) then return x.text end end end return true")
ok("menu : question, réglages, longue-vue", "MENU('Question avec capture').func() local a = BigiToolsAskFrame.shown BigiToolsAskFrame:Hide() MENU('Question sans capture').func() MENU('Réglages de BigiTools').func() local b = BigiToolsOptionsFrame.shown return a and b and CHAT_OUVERT[1] == '/bt ' and BigiToolsScreenButton.parent == Minimap")
rt.execute("for _, k in ipairs({ 'sacs' }) do if NS.fenetres[k] then NS.fenetres[k]:Hide() end end AVANCE(6)"); image("b-reglages")
ok("fenêtres de BigiTools à l'apparence de BIGILUA", "local n = 0 for _, t in ipairs(BigiToolsOptionsFrame.enfants) do if t.genre == 'Texture' and t.shown then n = n + 1 end end return n >= 3 or n")
rt.execute("BigiToolsOptionsFrame:Hide() for _, f in ipairs(CADRES) do if f.outil and f.outil[2] == 'BigiTools' then BOUTON_BT = f end if f.outil == nil and type(f.i) == 'table' and f.i.texture and f.scripts.OnUpdate and tostring(f.i.texture):find('grille') then TETE_ = f end end TETE_.survol = true TETE_.scripts.OnEnter(TETE_) AVANCE(1) BOUTON_BT.scripts.OnClick(BOUTON_BT) AVANCE(.5)"); image("b-menu")
ok("menu : une ligne à cocher garde la liste ouverte, une action la ferme", """local function vue(t) for _, f in ipairs(CADRES) do if type(f.t) == 'table' and f.t.texte == t and f.p and f.shown and f.parent.shown then return f end end end
local a = vue('Radar de groupes') if not a then return 'fermée' end a.scripts.OnClick(a) local b = vue('Radar de groupes') local r = BigiToolsDB.noRadar b.scripts.OnClick(b) local c = vue('Capture sans question') c.scripts.OnClick(c) TETE_.survol = false AVANCE(1) if CAPTURES ~= 1 then return 'capture ' .. CAPTURES end return r == true and not BigiToolsDB.noRadar and not vue('Capture sans question')""")
ok("bande de pixels : rien au-dessus d'elle", """local n = 'BigiToolsLiveStrip' local s = _G[n] if not s then for k in pairs(_G) do if type(k) == 'string' and k:find('Live') then return k end end end
for _, f in ipairs(CADRES) do if f ~= s and f.strate == 'TOOLTIP' and (f._niv or 0) >= 9999 then local p = f while p do if p == s then break end p = p.parent end if not p and f.nom ~= 'BigiToolsLiveHandle' then return tostring(f.nom) end end end return true""")
ok("carte : tracé refusé s'il est mal formé, accepté carte fermée", "return BigiUI.api == 1 and BigiUI.CarteVisible() == nil and not BigiUI.Trace('x', { c = 1 }) and BigiUI.Trace('bigitools', { c = 1, pts = CHEMIN, points = GIBIER, but = { 4757, -2572, 'Repaire des harpies' } }) and TRACES() == 0")
ok("carte : le tracé apparaît à l'ouverture, avec la chasse et la destination", "NS.CarteOuvre('petite') AVANCE(1.5) local a = TRACES() V.suit = false V.be = 9 AVANCE(1.5) local d = 0 for _, p in ipairs(V.pions) do if p.nom == 'Repaire des harpies' then d = d + 1 end end return BigiUI.CarteVisible() == 'petite' and a > 4 and d == 1 or a .. ' ' .. d")
image("b-carte-petite")
ok("carte : il suit le déplacement et le zoom", """local function bout() for _, f in ipairs(CADRES) do if f.genre == 'Ligne' and f.shown and f.parent == V.couches.trace and f.a then return f.a[2] end end end
V.suit = false V.be = 12 AVANCE(1.5) local a = bout() V.cx = V.cx + 1 AVANCE(.2) local b = bout() return a and b and math.abs((a - b) - 12) < 1.5 or tostring(a) .. ' ' .. tostring(b)""")
ok("carte : très près, les lignes restent dans la vue", "V.suit = true V.be = 180 AVANCE(3) for _, f in ipairs(CADRES) do if f.genre == 'Ligne' and f.shown and f.parent == V.couches.trace then for _, q in ipairs({ f.a, f.z }) do if math.abs(q[2]) > V.cadre:GetWidth() / 2 + 11 or math.abs(q[3]) > V.cadre:GetHeight() / 2 + 11 then return q[2] .. ' ' .. q[3] end end end end return true")
rt.execute("NS.CarteOuvre('grande') V.suit = false local x, y = V.Metres(1, 4950, -3000) V.Va(x, y, 22) AVANCE(2.5)"); image("b-carte-grande")
ok("carte : le filtre Itinéraire l'enlève", "local a = TRACES() NS.db.carteChemin = false V.Traces() local b = TRACES() NS.db.carteChemin = nil V.Traces() return a > 0 and b == 0 and POINTS() > 0")
ok("carte : mille sommets restent sous la limite", "local l = {} for i = 1, 3000 do l[i] = { 5200 - i / 4, -3400 + (i % 40) * 8 } end BigiUI.Trace('bigitools', { c = 1, pts = l }) local n = TRACES() return n > 0 and n <= 1000 or n")
ok("carte : autre continent, rien d'inventé ; effacement complet", "BigiUI.Trace('bigitools', { c = 999, pts = CHEMIN }) local a = TRACES() BigiUI.Trace('bigitools', nil) AVANCE(.5) for _, p in ipairs(V.pions) do if p.nom == 'Repaire des harpies' then return 'reste' end end return a == 0 and TRACES() == 0")
rt.execute("NS.CarteFerme() AVANCE(1)")
rt.execute("BigiToolsNeeds.chars['Elyan Brume-?'] = { { name = 'Mortemines', key = 'dm', tags = { 'dm' }, why = 'quête' } }")
ok("radar : l'alerte s'affiche, Chuchoter ouvre la messagerie", "BigiToolsNeeds.chars[(UnitFullName('player')) .. '-' .. (GetRealmName and GetRealmName() ~= '' and GetRealmName() or '?')] = BigiToolsNeeds.chars['Elyan Brume-?'] BigiToolsRadar.Test() AVANCE(1) return BigiToolsRadarAlert.shown")
ok("bouton Cibler : posé hors combat, macro intacte", "BigiToolsTarget.Set('Grull') AVANCE(.3) return BigiToolsMarkButton.shown and BigiToolsMarkButton.attrs.macrotext1:find('/targetexact Grull') and true")
image("b-ecran")
ok("bouton Cibler : entrée en combat sans erreur", "COMBAT = true EV('PLAYER_REGEN_DISABLED') BigiToolsTarget.Clear() AVANCE(.5) COMBAT = false EV('PLAYER_REGEN_ENABLED') AVANCE(.3) return not BigiToolsMarkButton.shown")
rt.execute("BigiToolsRadarAlert:Hide()")
ok("infobulles : BigiTools s'accroche au traitement du jeu", "local t, n = CreateFrame('Frame'), 0 t.AddDoubleLine = function() n = n + 1 end t.AddLine = function() n = n + 1 end BigiToolsItems = { t = 1, m = { x = { [42] = { 1200, 1 } } }, c = {}, held = {} } for _, f in ipairs(INFOBULLES) do f(t, { id = 42 }) end return n == 1 or n")
ok("messages : le personnage est noté pour l'app", "EV('CHAT_MSG_WHISPER', 'salut', 'Rokhan Vent', '', '', '', '', 0, 0, '', 0, 1, 'g1') AVANCE(.5) local x for _, c in pairs(BIGILUA_DB.messages or {}) do local d = c.l[#c.l] if d and d.s == 'salut' then x = d end end return x and x.p == UnitName('player') and x.k == BigiToolsKey or x and tostring(x.k) .. ' / ' .. tostring(BigiToolsKey) or 'pas rangé'")
# --- Anneau de la minicarte : ce que l'app lit à l'écran. Rien de BIGILUA ne doit le couvrir ni le toucher.
rt.execute("""BigiToolsNeeds.chars = {} EV('PLAYER_ENTERING_WORLD') AVANCE(3)
ZONE_ANNEAU = function() local x, y = Minimap:GetCenter() return x, y, BigiToolsRing.Radius() end
for _, f in ipairs(CADRES) do if type(f.t) == 'table' and f.t.texte == 'Garder cette disposition' and f.scripts.OnClick then f.scripts.OnClick(f, 'LeftButton') end end
for _, w in pairs(NS.Messages.fenetres or {}) do if w.Ferme then w.Ferme() end end
SUIVI_ORDRE = SUIVI_ORDRE or { 1, 2 } EV('QUEST_LOG_UPDATE') EV('QUEST_WATCH_LIST_CHANGED', 1, true) AVANCE(4)""")
ok("anneau : affiché autour de la minicarte, sans carré de pixels", "local x, y, r = ZONE_ANNEAU() return BigiToolsLiveRing.shown and not BigiToolsLiveStrip.shown and r > 105 and r < 120 and x + r < 1920 or tostring(r)")
ok("anneau : la minicarte n'a ni bougé ni changé de taille", "return Minimap.w == 198 and #Minimap.points == 1 and Minimap.echelle == 1")
ok("anneau : le bouton BIGILUA est à l'extérieur", "local x, y, r = ZONE_ANNEAU() local a, b = TETE_:GetCenter() local e = TETE_:GetEffectiveScale() return ((a * e - x) ^ 2 + (b * e - y) ^ 2) ^ .5 >= r + 18 or 'à ' .. ((a * e - x) ^ 2 + (b * e - y) ^ 2) ^ .5")
ok("anneau : aucun élément de BIGILUA dessus", """local x, y, r = ZONE_ANNEAU() local l = {}
for _, o in ipairs(RENDU()) do
  if (o.genre == 'texte' or o.a > .2) and o.r - o.l < 700 and o.t - o.b < 500 and not tostring(o.image):find('Ring') and not tostring(o.image):find('lueur') and not tostring(o.image):find('pan24') and not tostring(o.image):find('TrackingBorder') and not ((tostring(o.image):find('rond$') or tostring(o.image):find('orbite$')) and o.r - o.l < 40) and o.genre ~= 'ligne' then
    local px, py = math.max(o.l, math.min(x, o.r)), math.max(o.b, math.min(y, o.t))
    local fx, fy = math.max(math.abs(o.l - x), math.abs(o.r - x)), math.max(math.abs(o.b - y), math.abs(o.t - y))
    if ((px - x) ^ 2 + (py - y) ^ 2) ^ .5 < r and (fx ^ 2 + fy ^ 2) ^ .5 > r * .8 then l[#l + 1] = tostring(o.genre) .. ' ' .. tostring(o.image or o.texte) .. (' %d,%d,%d,%d'):format(o.l, o.b, o.r, o.t) end
  end
end return #l == 0 or table.concat(l, ' | '):sub(1, 400)""")
image("b-anneau")
# De bout en bout : c'est la flèche de BigiTools qui envoie, pas le test. Seule la quête du guide est fournie.
rt.execute("""ENVOIS = {} local vrai = BigiUI.Trace BigiUI.Trace = function(s, t) ENVOIS[#ENVOIS + 1] = t or false return vrai(s, t) end
OBJECTIF = { i = 1, guide = 'Guide', lines = { { text = 'Rapporter le fruit' } }, target = { c = POS[3], X = POS[1] - 300, Y = POS[2] + 200 }, mz = { { p = { POS[1] - 290, POS[2] + 190, POS[1] - 310, POS[2] + 215 } } } }
OBJECTIF.also = {} TICK, PLAN = BigiToolsSteps.Tick, BigiToolsSteps.Plan BigiToolsSteps.Tick = function() return OBJECTIF end BigiToolsSteps.Plan = function() return { title = 'Guide' } end BigiToolsGuide.Refresh() AVANCE(3)""")
image("b-fleche")
ok("flèche : boussole de BIGILUA à la place de l'ancienne", "local n = 0 for _, o in ipairs(RENDU()) do local i = tostring(o.image) if i:find('aiguille') then n = n + 1 end if i:find('Arrow') and o.a > 0 then return i end end return n == 1 or n")
ok("flèche : textes à la police de BIGILUA", "for _, o in ipairs(RENDU()) do if o.genre == 'texte' and o.texte:find('Rapporter le fruit') then return tostring(o.police):find('BIGILUA') and true or tostring(o.police) end end return 'texte absent'")
ok("flèche : « Fait » et « Retour » répondent encore", """local n, vrai, vrai2 = 0, BigiToolsSteps.Done, BigiToolsSteps.Back BigiToolsSteps.Done = function() n = n + 1 end BigiToolsSteps.Back = function() n = n + 10 return true end
for _, f in ipairs(CADRES) do if f.genre ~= 'Texture' and f.parent == BigiToolsGuideFrame and type(f.t) == 'table' and (f.t.texte == 'Fait' or f.t.texte == 'Retour') then f.scripts.OnClick(f, 'LeftButton') end end
BigiToolsSteps.Done, BigiToolsSteps.Back = vrai, vrai2 return n == 11 or n""")
ok("flèche : effacée, elle ne prend plus la souris ; revenue, elle la reprend", """local function b() for _, f in ipairs(CADRES) do if f.genre ~= 'Texture' and f.parent == BigiToolsGuideFrame and type(f.t) == 'table' and f.t.texte == 'Fait' then return f end end end
b().IsObjectType = function(_, g) return g == 'Button' end NS.roueVue = true AVANCE(1) local a, c = BigiToolsGuideFrame:IsMouseEnabled(), b():IsMouseEnabled() NS.roueVue = nil AVANCE(1)
return a == false and c == false and BigiToolsGuideFrame:IsMouseEnabled() and b():IsMouseEnabled() or tostring(a) .. tostring(c) .. ' ' .. BigiToolsGuideFrame:GetAlpha() .. tostring(BigiToolsGuideFrame:IsMouseEnabled()) .. tostring(b():IsMouseEnabled())""")
ok("messages du jeu : sous le guide quand il occupe leur place", """UIErrorsFrame:Hide() AVANCE(3) NS.Avis('essai de place') AVANCE(.5)
local b = BigiToolsGuideFrame:GetBottom() * BigiToolsGuideFrame:GetEffectiveScale() for _, o in ipairs(RENDU()) do if o.genre == 'texte' and o.texte:find('essai de place') then return o.t <= b + 1 or o.t .. ' / ' .. b end end return 'texte absent'""")
rt.execute("OBJECTIF.target = { c = POS[3], X = POS[1] + 5, Y = POS[2] + 2 } BigiToolsGuide.Refresh() AVANCE(2)"); image("b-fleche-arrivee")
rt.execute("OBJECTIF.target = { c = POS[3], X = POS[1] - 300, Y = POS[2] + 200 } BigiToolsGuide.Refresh() AVANCE(2)")
ok("flèche : carte fermée, un seul envoi par destination, pour la ligne au sol", "return #ENVOIS == 3 or #ENVOIS")
rt.execute("NS.db.trainee = false ENVOIS = {} OBJECTIF.target = { c = POS[3], X = POS[1] - 280, Y = POS[2] + 200 } BigiToolsGuide.Refresh() AVANCE(2)")
ok("flèche : ligne au sol éteinte et carte fermée, rien n'est envoyé", "local n = #ENVOIS NS.db.trainee = true return n == 0 or n")
ok("flèche : à l'ouverture de la carte, son chemin s'y dessine", "NS.CarteOuvre('petite') AVANCE(2.5) local t = ENVOIS[#ENVOIS] return t and t.c == POS[3] and t.but[3] == 'Rapporter le fruit' and #t.pts >= 2 and #t.points == 4 and TRACES() > 0 or #ENVOIS .. ' envois, ' .. TRACES() .. ' traits ' .. tostring(BigiToolsDB.guideError and BigiToolsDB.guideError.err)")
ok("flèche : sans changement, pas de nouvel envoi", "local n = #ENVOIS AVANCE(3) return #ENVOIS - n <= 1 or #ENVOIS - n")
ok("flèche : objectif terminé carte fermée, le chemin s'efface", "NS.CarteFerme() AVANCE(1) OBJECTIF = nil BigiToolsGuide.Refresh() AVANCE(3) local d = ENVOIS[#ENVOIS] BigiToolsSteps.Tick, BigiToolsSteps.Plan = TICK, PLAN return d == false or 'encore là'")
ok("aucune erreur dans les journaux", "for _, l in ipairs(BIGILUA_DB.journal or {}) do if l:find('ERREUR') then return l end end return not BigiToolsDB.guideError or BigiToolsDB.guideError.err")
with tempfile.TemporaryDirectory() as t:
    ps = []
    for k in range(4): f = pathlib.Path(t) / str(k); f.write_bytes(pickle.dumps(TIRAGES[k::4])); ps.append(subprocess.Popen([sys.executable, "-B", str(P / "tests/dessin.py"), str(f)]))
    ko += sum(p.wait() for p in ps)
sys.exit(1 if ko else 0)
