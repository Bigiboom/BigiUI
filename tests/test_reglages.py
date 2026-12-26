# Usage : python -B tests/test_reglages.py [partie]. Réglages : migration, profils, partage, thèmes, chaque option, chaque module éteint.
# Sans argument, les parties tournent en même temps.
import sys, os, pathlib, subprocess
ici = pathlib.Path(__file__).resolve().parent
PARTIES = ["base", "options", "themes", "eteints1", "eteints2", "eteints3"]
if len(sys.argv) < 2:
    ps = [(p, subprocess.Popen([sys.executable, "-B", __file__, p], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)) for p in PARTIES]
    ko = 0
    for p, x in ps: s = x.communicate()[0].decode("utf-8", "replace"); print(s, end=""); ko += x.returncode != 0
    sys.exit(1 if ko else 0)
sys.stdout.reconfigure(encoding="utf-8"); sys.path.insert(0, str(ici))
partie, ko = sys.argv[1], 0
def monte(reglages=""):
    os.environ["BIGILUA_REGLAGES"] = reglages
    import client
    return client.monte()
def ok(nom, v):
    global ko
    if v is not True: ko += 1
    print("ok  " if v is True else "KO  ", nom, "" if v is True else v, flush=True)
def erreurs(rt):
    l = [x[9:300] for x in rt.eval("table.concat(BIGILUA_DB.journal, '\\n')").splitlines() if "ERREUR" in x or "BLOQU" in x]
    return True if not l else " | ".join(l[:3])
# Une vie courte : combat, cible, groupe, menu, puis retour au calme.
VIE = """SOURIS = { 960, 90 } AVANCE(.6) GROUPE = { party1 = { 'Kharzog', 4800, 'WARRIOR' } } EV('GROUP_ROSTER_UPDATE')
COMBAT, CIBLE = true, true INCANTE = 'Éclair de givre' EV('PLAYER_REGEN_DISABLED') EV('PLAYER_TARGET_CHANGED') EV('NAME_PLATE_UNIT_ADDED', 'target') EV('UNIT_SPELLCAST_START', 'player') EV('UNIT_SPELLCAST_START', 'target') EV('UNIT_HEALTH', 'player') EV('UNIT_HEALTH', 'target') EV('UI_ERROR_MESSAGE', 1, 'Pas encore prêt.') AVANCE(.8)
COMBAT, CIBLE, INCANTE = false, false, nil EV('PLAYER_REGEN_ENABLED') EV('PLAYER_TARGET_CHANGED') SOURIS = { 1800, 60 } AVANCE(.8)"""
if partie == "base":
    rt = monte("BIGILUA_DB.version = 5 BIGILUA_DB.lamesFixes = true BIGILUA_DB.groupeFixe = false BIGILUA_DB.visages = false BIGILUA_DB.procs = false BIGILUA_DB.tailleLames = 1.2 BIGILUA_DB.roue = 'Y' BIGILUA_DB.places = { lames = { 4, 8 } } BIGILUA_DB.persos = { a = 1 }")
    ok("migration des anciens réglages", rt.execute("local p = BIGILUA_DB.profils['Général'] return p.modes.lames == 'toujours' and p.modes.groupe == 'auto' and p.cadrePortraits == 'image' and p.eteints.procs == true and p.tailleLames == 1.2 and p.roue == 'Y' and math.abs(p.places.lames[2] - 9.6) < .001 and BIGILUA_DB.tailleLames == nil and BIGILUA_DB.persos.a == 1 and NS.db.tailleLames == 1.2"))
    ok("valeur de départ : rien n'est enregistré", rt.execute("NS.db.tailleLames = .9 return NS.profil.tailleLames == nil and NS.db.tailleLames == .9"))
    ok("migration des places : disposition active et places enregistrées comprises", monte("BIGILUA_DB.version = 6 BIGILUA_DB.profils = { ['Général'] = { disposition = 'soigneur', tailleLames = 1.2, tailleGroupe = 1.1, places = { lames = { 100, 0 }, groupe = { 330, -96 } }, placesMain = { lames = { 50, 10 } }, echellesMain = {} } }").execute("local p = NS.profil return math.abs(p.places.lames[1] - 120) < .01 and p.places.groupe[1] == 330 and p.places.groupe[2] == 18 and p.disposition == 'soigneur' and math.abs(p.placesMain.lames[1] - 60) < .01 or p.places.lames[1] .. ' ' .. p.places.groupe[1] .. ' ' .. p.placesMain.lames[1]"))
    ok("migration : une disposition d'une version passée suit, un placement à la main reste", monte("BIGILUA_DB.version = 7 BIGILUA_DB.profils = { ['Général'] = { disposition = 'large', places = { joueur = { -36, 172 }, cible = { 36, 172 }, incantation = { 0, -24 }, fen_sacs = { 5, 6 } } }, B = { disposition = 'compact', places = { joueur = { 0, -12 }, cible = { 0, -12 }, incantation = { 0, -12 } }, echelles = { lames = .85 } }, C = { disposition = 'resserre', places = { joueur = { 101, 0 }, cible = { -100, 0 }, incantation = { 0, 160 }, groupe = { 380, -108 } } } }").execute("local q = BIGILUA_DB.profils local a, b, c = q['Général'], q.B, q.C return a.places.focus and a.places.focus[2] == 200 and a.places.fen_sacs[1] == 5 and b.echelles.manette == .9 and b.echelles.lames == .9 and c.places.joueur[1] == 101 and c.places.focus == nil and not NS.AMain() and BIGILUA_DB.version == 14"))
    ok("migration : la disposition resserrée de la 0.27 reçoit la place de l'alerte de contrôle", monte("BIGILUA_DB.version = 8 BIGILUA_DB.profils = { ['Général'] = { disposition = 'resserre', places = { joueur = { 94, 46 }, cible = { -94, 46 }, focus = { 0, 46 }, annexes = { 0, 46 }, familier = { 0, 46 }, incantation = { 0, 252 }, groupe = { 380, -14 } } } }").execute("local a = NS.profil.places return a.controle and a.controle[2] == 46 and not NS.AMain()"))
    ok("migration : un élément déplacé garde sa place, le reste suit", monte("BIGILUA_DB.version = 7 BIGILUA_DB.profils = { ['Général'] = { disposition = 'large', places = { joueur = { -36, 172 }, cible = { 36, 172 }, incantation = { 0, -24 }, degats = { 10, 0 }, annexes = { 7, 7 } } } }").execute("local a = NS.profil.places return a.focus and a.focus[2] == 200 and a.degats[1] == 10 and a.annexes[1] == 7"))
    ok("migration : la disposition compacte de la 0.30 reçoit la taille des ressources de classe", monte("BIGILUA_DB.version = 10 BIGILUA_DB.profils = { ['Général'] = { disposition = 'compact', places = { joueur = { 0, -6 }, cible = { 0, -6 }, incantation = { 0, -6 }, manette = { 0, -12 } }, echelles = { lames = .9 } } }").execute("return BIGILUA_DB.profils['Général'].echelles.combo == .9"))
    ok("migration : alertes de proc réduites puis remontées à la main, elles reviennent au centre", monte("BIGILUA_DB.version = 11 BIGILUA_DB.profils = { ['Général'] = { tailleProcs = .65, places = { procs = { -4, 64 }, carte = { 8, 12 } } }, Autre = { places = { procs = { 20, 40 } } } }").execute("local g, a = BIGILUA_DB.profils['Général'], BIGILUA_DB.profils.Autre return g.places.procs == nil and g.places.carte[2] == 12 and a.places.procs[2] == 40"))
    ok("migration : une place choisie pour les messages reste où elle se voyait", monte("BIGILUA_DB.version = 12 BIGILUA_DB.profils = { ['Général'] = { tailleInterface = .5, places = { messages = { 10, 100 } }, placesMain = { messages = { 10, 100 } } }, Autre = { places = { messages = { 20, 40 } } } }").execute("local g, a = BIGILUA_DB.profils['Général'], BIGILUA_DB.profils.Autre return g.places.messages[2] == -65 and g.placesMain.messages[2] == -65 and a.places.messages[2] == 40"))
    ok("migration : un suivi agrandi et déplacé reste où il se voyait", monte("BIGILUA_DB.version = 13 BIGILUA_DB.profils = { ['Général'] = { tailleSuivi = 1.5, places = { suivi = { 10, 100 } } }, Autre = { places = { suivi = { 20, 40 } } }, Grand = { tailleInterface = 1.5, places = { suivi = { 0, 200 } } } }").execute("local g, a = BIGILUA_DB.profils['Général'], BIGILUA_DB.profils.Autre return g.places.suivi[2] == -103 and a.places.suivi[2] == 40 and BIGILUA_DB.profils.Grand.places.suivi[2] == 48 or g.places.suivi[2] .. ' ' .. a.places.suivi[2]"))
    ok("migration : un cadre du familier déplacé reste où il se voyait, celui d'une disposition suit", monte("BIGILUA_DB.version = 13 BIGILUA_DB.profils = { ['Général'] = { places = { familier = { 200, 10 } } }, B = { disposition = 'resserre', places = { familier = { 0, 46 } } } }").execute("local q = BIGILUA_DB.profils return q['Général'].places.familier[1] == 72 and q.B.places.familier[1] == 0 or q['Général'].places.familier[1] .. ' ' .. q.B.places.familier[1]"))
    ok("clé abîmée dans les places : l'addon se charge", monte("BIGILUA_DB.version = 7 BIGILUA_DB.profils = { ['Général'] = { disposition = 'large', places = { [1] = { 1, 2 } } }, B = { disposition = 'soigneur', places = { [2] = { 1, 2 } } } }").execute("return BIGILUA_DB.version == 14 and NS.profil.places[1] == nil"))
    ok("import d'un profil d'une version passée : places actuelles", rt.execute("local p = NS.ImporteProfil('BigiUI1;disposition=soigneur;places.groupe=330,-96') return p.places.groupe[2] == 18 or p.places.groupe[2]"))
    ok("import d'un profil de la 1.0.15 : le suivi et le familier restent où ils se voyaient", rt.execute("local p = NS.ImporteProfil('BigiUI1;tailleSuivi=1.5;places.suivi=10,100;places.familier=200,10') local q = NS.ImporteProfil('BigiUI1;version=14;tailleSuivi=1.5;places.suivi=10,100;places.familier=200,10') return p.places.suivi[2] == -103 and p.places.familier[1] == 72 and q.places.suivi[2] == 100 and q.places.familier[1] == 200 or p.places.suivi[2] .. ' ' .. p.places.familier[1] .. ' ' .. q.places.suivi[2]"))
    ok("import d'un profil de la 1.0.15 : les messages restent où ils se voyaient", rt.execute("local p = NS.ImporteProfil('BigiUI1;tailleInterface=.6;places.messages=10,100') return p.places.messages[2] == -32 or p.places.messages[2]"))
    ok("export puis import : même profil", rt.execute("NS.db.theme = 'encre' NS.db.couleurs.mana = { .1, .2, .3 } NS.db.eteints['plaques de nom'] = true local t = NS.ExporteProfil() local p, n = NS.ImporteProfil(t) return p and p.theme == 'encre' and p.couleurs.mana[3] == .3 and math.abs(p.places.lames[1] - 4.8) < .001 and p.eteints['plaques de nom'] == true and p.modes.lames == 'toujours' and p.roue == NS.db.roue and not t:find('roue') and n > 6 or t"))
    ok("profil partagé : vente et réparation automatiques jamais transmises", rt.execute("NS.db.venteAuto, NS.db.repareAuto = true, true local s = NS.ExporteProfil() NS.db.venteAuto, NS.db.repareAuto = false, false local p = NS.ImporteProfil('BigiUI1;venteAuto=true;repareAuto=true;tailleLames=1.1') return not s:find('Auto=') and not p.venteAuto and not p.repareAuto and p.tailleLames == 1.1"))
    ok("import : texte étranger refusé", rt.execute("local p, m = NS.ImporteProfil('bonjour') return p == nil and type(m) == 'string'"))
    ok("import : valeurs hors limites bornées ou refusées", rt.execute("""local p = NS.ImporteProfil('BigiUI1;compteurLignes=900;cadreLarge=1e9;tailleLames=-5;lueurs=nan;places.lames=1e300,2;places.cible=9999,2;echelles.joueur=50;couleurs.mana=9,-1,.5;theme=autre;theme2=encre;modes.lames=jamais;eteints.inconnu=true;roue=W;forme=x')
return p.compteurLignes == 12 and p.cadreLarge == nil and p.tailleLames == .6 and p.lueurs == nil and p.places.lames == nil and p.places.cible[1] == 4000 and p.echelles.joueur == 2 and p.couleurs.mana[1] == 1 and p.couleurs.mana[2] == 0 and p.theme == nil and p.theme2 == nil and p.modes == nil and p.eteints == nil and p.roue == NS.db.roue and p.forme == nil"""))
    ok("import : valeur du mauvais type ignorée", rt.execute("local p = NS.ImporteProfil('BigiUI1;tailleLames=abc;inconnu=1;places.lames=oui;anims=false;messages=1') return p.tailleLames == nil and p.inconnu == nil and p.places == nil and p.messages == nil and p.anims == false"))
    ok("profil par personnage", rt.execute("local n = NS.AjouteProfil('Raid', NS.CopieProfil(NS.profil)) local a = NS.ProfilChoisi() == 'Raid' and NS.nomProfil == 'Général' NS.SupprimeProfil('Raid') local b = BIGILUA_DB.profils.Raid ~= nil NS.ChoisitProfil('Général') NS.SupprimeProfil('Raid') return a and b and BIGILUA_DB.profils.Raid == nil and BIGILUA_DB.profils['Général'] ~= nil"))
    # Retours dans l'ordre de la documentation du client : nom, son, voix. PlaySound refuse un texte, comme le jeu.
    ok("message d'erreur : le bon son, et toujours le texte", rt.execute("local info, joue, dit = nil, {}, 0 local a, b, c = GetGameMessageInfo, PlaySound, C_Sound GetGameMessageInfo = function() return unpack(info, 1, 3) end PlaySound = function(n) if type(n) ~= 'number' then error('son') end joue[#joue + 1] = 's' .. n end C_Sound = setmetatable({ PlayVocalErrorSound = function(n) joue[#joue + 1] = 'v' .. n end }, { __index = c }) for i, x in ipairs({ { 'E', nil, 17 }, { 'E', 847 }, { 'E' }, { 'E', 850, 21 } }) do info = x EV('UI_ERROR_MESSAGE', i, 'Erreur ' .. i) AVANCE(.1) for _, f in ipairs(CADRES) do if f.texte == 'Erreur ' .. i then dit = dit + 1 break end end end GetGameMessageInfo, PlaySound, C_Sound = a, b, c local s = table.concat(joue, ' ') .. ' ' .. dit return s == 'v17 s847 v21 4' or s"))
    ok("message répété : une seule ligne", rt.execute("local n = 0 for i = 1, 5 do EV('UI_ERROR_MESSAGE', 1, 'Pas encore prêt.') AVANCE(.1) end for _, f in ipairs(CADRES) do if f.texte == 'Pas encore prêt.' then n = n + 1 end end return n == 1 or n"))
    ok("raid jamais sur le centre, dans chaque disposition", rt.execute("local r = BIGILUARaid local avant = r.shown r.shown = true for _, d in ipairs(NS.DISPOSITIONS) do NS.PoseDisposition(d) AVANCE(.1) local e = r:GetEffectiveScale() / UIParent:GetEffectiveScale() local x2, y1, y2 = r:GetRight() * e, r:GetBottom() * e, r:GetTop() * e local L, H = UIParent:GetWidth(), UIParent:GetHeight() if x2 > L / 2 - 40 and y1 < H * .6 and y2 > H * .4 then return d.cle .. ' ' .. x2 end end r.shown = avant return true"))
    ok("zone à déplacer du raid : exactement sur le raid", rt.execute("for _, p in ipairs(NS.poignees) do if p.place == 'raid' then local r = BIGILUARaid local _, _, _, x, y = r:GetPoint() return p.racine == r.parent and p.x == 40 and p.y == -300 and p.l == r:GetWidth() and p.h == r:GetHeight() end end"))
    ok("disposition précédente rendue, places à la main comprises", rt.execute("NS.profil.places = { lames = { 12, 34 } } NS.profil.disposition = nil NS.PoseDisposition(NS.DISPOSITIONS[2]) local a = NS.db.places.lames == nil NS.RetourDisposition() local b = NS.db.places.lames and NS.db.places.lames[1] == 12 NS.profil.places = {} return a and b"))
    ok("places à la main gardées après plusieurs dispositions", rt.execute("NS.profil.places = { lames = { 12, 34 } } NS.profil.disposition, NS.profil.placesMain = nil, nil for _, i in ipairs({ 4, 4, 2, 5 }) do NS.PoseDisposition(NS.DISPOSITIONS[i]) end NS.PlacesMain() local a = NS.db.places.lames and NS.db.places.lames[1] == 12 and NS.db.places.lames[2] == 34 NS.profil.places, NS.profil.placesMain = {}, nil return a"))
    ok("accueil : la disposition se choisit d'un clic, une seule fois", rt.execute("NS.Accueil() local f = BIGILUAAccueil local a = f.shown EV('PLAYER_REGEN_DISABLED') local b = f.shown EV('PLAYER_REGEN_ENABLED') local c = f.shown f:Hide() local d = BIGILUA_DB.accueilVu BIGILUA_DB.accueilVu = nil return a and not b and c and d"))
    ok("places à la main : une retouche n'écrase rien, les tailles reviennent, l'export les ignore", rt.execute("local p = NS.profil p.echellesMain = nil p.places, p.echelles, p.disposition, p.placesMain = { lames = { 120, 34 } }, { lames = 1.2 }, nil, nil NS.PoseDisposition(NS.DISPOSITIONS[5]) p.places.joueur[1] = p.places.joueur[1] + 100 NS.PoseDisposition(NS.DISPOSITIONS[4]) local x = NS.ExporteProfil():find('Main') NS.PlacesMain() local a = NS.db.places.lames[1] == 120 and NS.db.echelles.lames == 1.2 and NS.db.places.joueur == nil p.places, p.echelles, p.placesMain, p.echellesMain = {}, {}, nil, nil NS.Echelles() return a and not x"))
    # Compteur, joueur et liste de quêtes au plus long : lus dans l'addon. Lames, incantation, groupe : emprises recopiées. Chaque disposition, 16 et 24 lames, écrans 16:9 et 16:10.
    # La discussion du jeu occupe les 470 premiers pixels : 24 lames, le maximum, restent à côté.
    ok("barre de sorts : 24 lames ne touchent pas la discussion", rt.execute("return 960 - 24 * (NS.db.lameLarge + NS.db.lameEcart) / 2 > 480"))
    ok("aucun élément n'en couvre un autre", rt.execute(r"""
local P = {} for _, p in ipairs(NS.poignees) do P[p.place] = p end
local out = {} local w0, d0 = UIParent.GetWidth, NS.demiLames local f for _, p in ipairs(NS.poignees) do if p.place == 'degats' then f = p.sur end end
for _, demi in ipairs({ 'actuel', 672 }) do for _, W in ipairs({ 1920, 1728 }) do for _, d in ipairs(NS.DISPOSITIONS) do
  local TAILLE = { lames = 'tailleLames', joueur = 'tailleCadres', cible = 'tailleCadres', incantation = 'tailleCadres', groupe = 'tailleGroupe', degats = 'tailleCompteur' }
  local function k(n) return (d.echelles[n] or 1) * (TAILLE[n] and NS.db[TAILLE[n]] or 1) end
  local function o(n) local v = d.places[n] or { 0, 0 } return v[1], v[2] end
  local D = demi == 'actuel' and d0 or demi
  local R = {} NS.demiLames = D UIParent.GetWidth = function() return W end NS.PoseDisposition(d)
  local function bas(n, x1, x2, y1, y2) local s, a, b = k(n), o(n) R[#R + 1] = { n, x1 * s + a, x2 * s + a, y1 * s + b, y2 * s + b } end
  local j = P.joueur local E, B0, L, H = -j.x, j.y, j.l, j.h
  bas('lames', -D, D, 40, 128) bas('joueur', -E - L - 84, -E, B0 - 40, B0 + H + 18) bas('cible', E, E + L + 84, B0 - 74, B0 + H + 18) bas('incantation', -140, 140, B0 + 22, B0 + 62)
  local s, a, b = k('groupe'), o('groupe') R[#R + 1] = { 'groupe', -W / 2 + 40 * s + a, -W / 2 + 400 * s + a, 1080 - 520 * s + b, 1080 - 300 * s + b }
  local s = k('degats') local y, h = f.points[1][5], f:GetHeight() R[#R + 1] = { 'degats', W / 2 - (28 + NS.db.compteurLarge) * s, W / 2 - 28 * s, y * s, (y + h) * s }
  local ts = NS.db.tailleSuivi R[#R + 1] = { 'suivi', W / 2 - 330 * ts, W / 2, 1080 - (338 + NS.LimiteSuivi()) * ts, 1080 - 336 * ts }
  -- Discussion du jeu, taille d'origine relevée en jeu : 550 sur 280 en bas à gauche.
  if W == 1920 and demi == 'actuel' then R[#R + 1] = { 'discussion', -W / 2, -W / 2 + 550, 30, 310 } end
  for i = 1, #R do for q = i + 1, #R do local u, v = R[i], R[q] local dx, dy = math.min(u[3], v[3]) - math.max(u[2], v[2]), math.min(u[5], v[5]) - math.max(u[4], v[4]) if dx > 4 and dy > 4 then out[#out + 1] = d.cle .. ' ' .. W .. ' lames=' .. math.floor(D) .. ' : ' .. u[1] .. '/' .. v[1] .. ' ' .. math.floor(dx) .. 'x' .. math.floor(dy) end end end
end end end
UIParent.GetWidth, NS.demiLames = w0, d0 NS.PoseDisposition(NS.DISPOSITIONS[1]) return #out == 0 or table.concat(out, ' | ')"""))
    ok("échelle générale : elle multiplie chaque élément, rien ne sort de l'écran, la minicarte ne bouge pas", rt.execute(r"""
local out, W, H = {}, 1920, 1080 local function e(r) return r.echelle / (UIParent:GetHeight() / 1080) end
local avant = {} for _, p in ipairs(NS.poignees) do avant[p.place] = e(p.racine) end
for _, g in ipairs({ .6, .8, 1.2, 1.5 }) do for _, d in ipairs(NS.DISPOSITIONS) do
  NS.db.tailleInterface = nil NS.PoseDisposition(d) for _, p in ipairs(NS.poignees) do avant[p.place] = e(p.racine) end
  NS.db.tailleInterface = g NS.Echelles()
  for _, p in ipairs(NS.poignees) do
    local k = e(p.racine) if math.abs(k - avant[p.place] * (p.place == 'menu' and math.min(1, g) or g)) > .001 then out[#out + 1] = p.place .. ' x' .. k / avant[p.place] end
    if not p.sur then
      local pt = p.racine.points[1] local x, y = pt[4] * k, pt[5] * k local a, q = p.point, NS.BORDS[p.place] and p.point or 'BOTTOM' local l, h = p.l * k, p.h * k
      local gx = (q:find('LEFT') and 0 or q:find('RIGHT') and W or W / 2) + p.x * k + x - (a:find('LEFT') and 0 or a:find('RIGHT') and l or l / 2)
      local by = (q:find('TOP') and H or q:find('BOTTOM') and 0 or H / 2) + p.y * k + y - (a:find('TOP') and h or a:find('BOTTOM') and 0 or h / 2)
      if l < W and h < H and (gx < -1 or gx + l > W + 1 or by < -1 or by + h > H + 1) then out[#out + 1] = d.cle .. ' ' .. g .. ' ' .. p.place .. ' ' .. math.floor(gx) .. ',' .. math.floor(by) end
      if p.place == 'suivi' and math.abs(by + h - (H - 304)) > 1 and by > 1 then out[#out + 1] = 'suivi décollé de la minicarte à ' .. g .. ' ' .. d.cle .. ' ' .. by + h end
    end
  end end end
NS.db.tailleInterface = nil NS.PoseDisposition(NS.DISPOSITIONS[1]) NS.Echelles() return #out == 0 and MinimapCluster.echelle == 1 and BIGILUARacineFenetre == nil or table.concat(out, ' | ', 1, math.min(#out, 8))"""))
    ok("échelle générale : les messages restent au-dessus de la discussion, le suivi juste sous la minicarte", rt.execute("local d = {} for _, g in ipairs({ .6, .75, 1, 1.5 }) do NS.db.tailleInterface = g for place, bord in pairs({ messages = 330, suivi = -338 }) do local vu = place == 'suivi' and -304 or bord for _, t in ipairs({ 1, .8, 1.5 }) do local x, y = NS.Decalage(place, g * t) if math.abs(bord * g * t + y - vu) > .5 and (place == 'suivi' or t == 1) then d[#d + 1] = place .. ' ' .. g .. ' ' .. t .. ' : ' .. y end end end end NS.db.tailleInterface = nil return #d == 0 or table.concat(d, ' | ')"))
    ok("échelle générale : après un déplacement hors de l'écran, la place gardée est celle qui se voit", rt.execute("NS.db.tailleInterface = 1.5 local p for _, x in ipairs(NS.poignees) do if x.place == 'familier' then p = x end end NS.db.places.familier = { -1000, 0 } NS.Echelles() local a = p.racine.points[1][4] NS.GardePlace(p) local v = NS.db.places.familier[1] NS.Echelles() local b = p.racine.points[1][4] NS.db.places.familier = nil NS.db.tailleInterface = nil NS.Echelles() return v > -1000 and math.abs(a - b) < 1 or v .. ' ' .. a .. ' ' .. b"))
    # Effets, totems, focus, familier et incantation : positions lues dans l'addon, 16 effets négatifs sur le joueur, 8 à soi et 12 aux autres sur la cible.
    ok("effets, totems, focus et familier ne se couvrent pas", rt.execute(r"""
local P = {} for _, p in ipairs(NS.poignees) do P[p.place] = p end
local TD, out, w8 = NS.db.cadreTailleDebuffs, {}, 0
local TAILLE = { joueur = 'tailleCadres', cible = 'tailleCadres', annexes = 'tailleCadres', focus = 'tailleCadres', familier = 'tailleCadres', incantation = 'tailleCadres', controle = 'tailleCadres', manette = 'manetteTaille', combo = 'tailleCombo' }
for _, W in ipairs({ 1920, 1728 }) do for _, croix in ipairs({ false, true }) do
for _, f in ipairs(CADRES) do if f.large_ then w8 = math.max(w8, f.large_) end end
for _, d in ipairs(NS.DISPOSITIONS) do
  local R = {}
  local function pose(n, de, x1, x2, y1, y2) local s, v = (d.echelles[de] or 1) * (TAILLE[de] and NS.db[TAILLE[de]] or 1), d.places[de] or { 0, 0 } R[#R + 1] = { n, x1 * s + v[1], x2 * s + v[1], y1 * s + v[2], y2 * s + v[2], de } end
  local j, c, a, f, m, i = P.joueur, P.cible, P.annexes, P.focus, P.familier, P.incantation
  local L, H, Y = j.l, j.h, j.y + j.h
  pose('joueur', 'joueur', j.x - L, j.x, j.y, Y) pose('cible', 'cible', c.x, c.x + L, c.y, Y)
  local parL = math.floor((L + 4) / (TD + 4))
  pose('négatifs', 'joueur', j.x - L, j.x - L + parL * (TD + 4), Y + 8, Y + 8 + math.ceil(math.min(16, 2 * parL) / parL) * (TD + 8) - 8)
  local parC = math.floor((w8 + 4) / (TD + 4)) local rangs = math.ceil(8 / parC)
  pose('à soi', 'cible', c.x, c.x + parC * (TD + 4), Y + 8, Y + 8 + rangs * (TD + 8) - 8)
  local t8 = math.floor(TD * .8) pose('aux autres', 'cible', c.x, c.x + L, Y + 16 + TD, Y + 16 + TD + 2 * t8 + 8)
  local TB = NS.db.cadreTailleBuffs pose('améliorations', 'joueur', j.x - L, j.x, j.y - 14 - TB, j.y - 14) pose('améliorations de la cible', 'cible', c.x, c.x + L, c.y - 46 - TB, c.y - 46)
  if W == 1920 then R[#R + 1] = { 'discussion', -W / 2, -W / 2 + 550, 30, 310 } end
  local sg, vg = (d.echelles.groupe or 1) * NS.db.tailleGroupe, d.places.groupe or { 0, 0 } for n = 0, 3 do local pas = NS.db.groupeHaut + NS.db.groupeEcart R[#R + 1] = { 'allié ' .. n + 1, -W / 2 + 40 * sg + vg[1], -W / 2 + (50 + NS.db.groupeLarge + 46) * sg + vg[1], 1080 - (300 + n * pas + NS.db.groupeHaut) * sg + vg[2], 1080 - (300 + n * pas) * sg + vg[2] } end
  -- La croix, carte par carte, chaque groupe à sa place.
  if croix then for g, q in pairs(NS.Manette.PLACES) do for n = 1, 8 do
    local S = ({ { -1, 0 }, { 0, 1 }, { 1, 0 }, { 0, -1 } })[(n - 1) % 4 + 1] local e = q[4]
    local x, yy = q[1] + (n < 5 and -1 or 1) * q[2] + S[1] * 62 * e, q[3] + S[2] * 48 * e
    pose('croix ' .. g, 'manette', x - 29 * e, x + 29 * e, yy - 22 * e, yy + 22 * e)
  end end end
  pose('totems', 'annexes', a.x - a.l, a.x, a.y - 14, a.y + a.h) pose('focus', 'focus', f.x, f.x + f.l, f.y, f.y + f.h) pose('familier', 'familier', m.x - m.l, m.x, m.y, m.y + m.h) pose('incantation', 'incantation', -140, 140, i.y - 10, i.y + 40) if not croix then pose('ressources de classe', 'combo', -115, 115, 134, 172) end
  local X = math.min(390, W / 2 - 380 - 170) pose('tirages', 'tirages', X - 170, X + 170, 672, 672 + 4 * 80 - 6) pose('contrôle', 'controle', -145, 145, 514, 578) pose('jauges', 'jauges', -118, 118, 1080 - 304, 1080 - 190)
  pose('usure', 'usure', W / 2 - 234, W / 2 - 24, 62, 88) local ts = NS.db.tailleSuivi R[#R + 1] = { 'objectifs', W / 2 - 330 * ts, W / 2, 1080 - (338 + NS.LimiteSuivi()) * ts, 1080 - 336 * ts }
  for i = 1, #R do for q = i + 1, #R do local u, v = R[i], R[q] local dx, dy = math.min(u[3], v[3]) - math.max(u[2], v[2]), math.min(u[5], v[5]) - math.max(u[4], v[4]) if dx > 2 and dy > 2 and not (u[1]:find('^croix') and v[1]:find('^croix')) then out[#out + 1] = d.cle .. ' ' .. W .. ' ' .. u[1] .. '/' .. v[1] .. ' ' .. math.floor(dx) .. 'x' .. math.floor(dy) end end end
end
end end
return #out == 0 or table.concat(out, ' | ')"""))
    ok("compteur au-dessus de la cible, cadres agrandis ou élargis", rt.execute("local f for _, p in ipairs(NS.poignees) do if p.place == 'degats' then f = p.sur end end local w, r = UIParent.GetWidth, nil for _, W in ipairs({ 1920, 1728 }) do for _, c in ipairs({ { 1, 330 }, { 1.2, 330 }, { 1, 460 }, { 1.2, 460 } }) do UIParent.GetWidth = function() return W end NS.db.tailleCadres, NS.db.cadreLarge = c[1], c[2] NS.CaleCompteur() local y, h = f.points[1][5], f:GetHeight() if (252 + c[2]) * c[1] > W / 2 - 328 and y < 332 * c[1] and y + h > 154 * c[1] then r = W .. ' ' .. c[1] .. ' ' .. c[2] .. ' ' .. y .. ' ' .. h end end end UIParent.GetWidth = w NS.db.tailleCadres, NS.db.cadreLarge = 1, 330 NS.CaleCompteur() return r or true"))
    ok("élément à 120 % : son décalage reste celui de la souris", rt.execute("NS.db.places.degats, NS.db.tailleCompteur = { 60, 24 }, 1.2 NS.Echelles() local p, s = BIGILUADegats.points[1], BIGILUADegats:GetScale() NS.db.places.degats, NS.db.tailleCompteur = nil, 1 NS.Echelles() return math.abs(p[4] * 1.2 - 60) < .01 and math.abs(p[5] * 1.2 - 24) < .01 or p[4] .. ' ' .. p[5]"))
    ok("une disposition garde la place des fenêtres", rt.execute("local p = NS.profil p.places = { fen_sacs = { 10, 20 } } NS.PoseDisposition(NS.DISPOSITIONS[2]) local v = p.places.fen_sacs and p.places.fen_sacs[1] == 10 and not next(p.placesMain or {}) NS.PoseDisposition(NS.DISPOSITIONS[1]) p.places.fen_sacs = nil return v"))
    ok("places enregistrées reprises : les fenêtres ne bougent pas", rt.execute("local p = NS.profil p.places, p.placesMain, p.echellesMain = { fen_sacs = { 10, 20 } }, { lames = { 8, 8 }, fen_sacs = { 1, 1 } }, {} NS.PlacesMain() local v = p.places.fen_sacs[1] == 10 and p.places.lames[1] == 8 p.places, p.placesMain, p.echellesMain = {}, nil, nil NS.PoseDisposition(NS.DISPOSITIONS[1]) return v"))
    ok("une fenêtre déplacée seule n'est pas un placement", rt.execute("local p = NS.profil p.places, p.echelles, p.placesMain, p.echellesMain = { fen_sacs = { 10, 20 } }, {}, nil, nil local a = NS.GardePlaces() local v = not a and not NS.AMain() p.places = {} return v"))
    ok("garder les places d'origine n'efface pas la sauvegarde", rt.execute("local p = NS.profil p.places, p.echelles, p.placesMain = {}, {}, { lames = { 8, 8 } } local a = NS.GardePlaces() local b = p.placesMain.lames ~= nil p.placesMain = nil return not a and b"))
    ok("dispositions sans erreur", rt.execute("for _, d in ipairs(NS.DISPOSITIONS) do NS.PoseDisposition(d) AVANCE(.1) end NS.PoseDisposition(NS.DISPOSITIONS[1]) return next(NS.db.places) == nil"))
    ok("aucune erreur", erreurs(rt))
    ok("réglages : annuler revient en arrière", rt.execute("local a, b for _, p in ipairs(NS.Catalogue()) do for _, o in ipairs(p) do if o.cle == 'lameHaut' then a = o elseif o.cle == 'plaqueHaut' then b = o end end end local x, y = NS.LitOption(a), NS.LitOption(b) NS.EcritOption(a, 60) NS.EcritOption(a, 70) AVANCE(2) NS.EcritOption(b, 20) NS.AnnuleOption() local un = NS.LitOption(b) == y and NS.LitOption(a) == 70 NS.AnnuleOption() return un and NS.LitOption(a) == x"))
    # Liste des objectifs
    rt.execute("""AVANCE(2) BLOC = function(t) for _, f in ipairs(CADRES) do if f.q and f.q.titre == t and f.shown then return f end end end
LIGNE = function(b, i) return b.lignes[i] end""")
    ok("suivi : quêtes puis hauts faits, la liste du jeu cachée", rt.execute("local a, b, c = BLOC('Plumes pour Grull'), BLOC('Le bosquet corrompu'), BLOC('Explorer Orneval') if not (a and b and c) then return tostring(a) .. tostring(b) .. tostring(c) end if ObjectiveTrackerFrame.parent.shown then return 'visible' end return a.but == 0 and b.but > a.but and c.but > b.but and #c.q.lignes == 1 and c.q.lignes[1].a == 12 or table.concat({ a.but, b.but, c.but, #c.q.lignes, tostring(c.q.lignes[1].a) }, ' ')"))
    ok("suivi : un compte qui monte avance la jauge", rt.execute("local l = LIGNE(BLOC('Plumes pour Grull'), 1) local v = l.v AVANCEES[1] = 2 EV('QUEST_LOG_UPDATE') AVANCE(.1) local e = l.e AVANCE(2) return l.v > v + .2 and e ~= nil and l.n.texte == '6 / 7'"))
    ok("suivi : quête finie, quête rendue", rt.execute("FINIES[1] = true EV('QUEST_LOG_UPDATE') AVANCE(.5) local b = BLOC('Plumes pour Grull') local fini = b.coche.shown and #b.q.lignes == 1 SUIVI_ORDRE = { 4, 2 } EV('QUEST_TURNED_IN', 1) AVANCE(2) return fini and not BLOC('Plumes pour Grull') and BLOC('Le bosquet corrompu').but == 0"))
    ok("suivi : objet de quête prêt à servir, figé en combat", rt.execute("local o = BIGILUAObjetQuete1 local bon = o.shown and o.attrs.item == 'item:5462:0' COMBAT = true EV('PLAYER_REGEN_DISABLED') SUIVI_ORDRE = { 2 } EV('QUEST_WATCH_LIST_CHANGED', 4) AVANCE(2) local garde = o.shown COMBAT = false EV('PLAYER_REGEN_ENABLED') AVANCE(1) return bon and garde and not o.shown"))
    ok("suivi : beaucoup de quêtes, la molette fait défiler", rt.execute("SUIVI_ORDRE = { 1, 2, 3, 4, 5 } NS.db.suiviMax = 2 EV('QUEST_LOG_UPDATE') AVANCE(1) local a = BLOC('Plumes pour Grull') ~= nil and BLOC('La chasse au kodo') == nil for _, f in ipairs(CADRES) do if f.scripts.OnMouseWheel and f.plein then f.scripts.OnMouseWheel(f, -1) f.scripts.OnMouseWheel(f, -1) end end AVANCE(1) NS.db.suiviMax = nil return a and BLOC('La chasse au kodo') ~= nil and BLOC('Plumes pour Grull') == nil"))
    ok("suivi : clics", rt.execute("local b = BLOC('La chasse au kodo') b.scripts.OnClick(b, 'LeftButton') AVANCE(1) local carte = BigiUI.CarteVisible() ~= nil NS.CarteFerme() local n = #APPELS EV('QUEST_LOG_UPDATE') AVANCE(1) local h = BLOC('Explorer Orneval') if h then h.scripts.OnClick(h, 'LeftButton') end NS.JournalQuete(4) AVANCE(1) local j = NS.fenetres.journal.temoin:IsShown() NS.fenetres.journal.temoin:Hide() return carte and j"))
    ok("suivi : aucune erreur", erreurs(rt))
    # Ce que le jeu montrait et qui doit rester visible.
    ok("statut : JcJ minuté, repos, chef", rt.execute("JCJ.player = true REPOS = true AVANCE(1.2) for _, f in ipairs(CADRES) do if f.unite == 'player' and f.niveau and f.statut_ then local s = f.statut_ JCJ.player = nil REPOS = false return s:find('JcJ') and s:find('4:32') and s:find('Repos') and s:find('Chef') and true or s end end return 'cadre absent'"))
    ok("cible de la cible cliquable", rt.execute("return BIGILUACadre_targettarget.attrs.unit == 'targettarget' and BIGILUACadre_targettarget.attrs.type1 == 'target'"))
    ok("réputation suivie", rt.execute("SUIVIE = { name = 'Cercle cénarien', reaction = 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000, currentStanding = 4500 } EV('UPDATE_FACTION') AVANCE(.2) local function lu() for _, o in pairs(RENDU()) do if type(o.texte) == 'string' and o.texte:find('Cercle cénarien') then return o.texte end end end SOURIS = { 960, 4 } AVANCE(1) local a = lu() SUIVIE = nil EV('UPDATE_FACTION') AVANCE(.5) return a and a:find('1500 / 6000') and not lu() and true or tostring(a)"))
    ok("sous-zone annoncée, une seule fois", rt.execute("local n, l, m = 0, nil, NS.Moment NS.Moment = function(o) n = n + 1 l = o m(o) end local g = GetSubZoneText GetSubZoneText = function() return 'La Croisée' end EV('ZONE_CHANGED') AVANCE(.6) EV('ZONE_CHANGED') AVANCE(.6) GetSubZoneText = g NS.Moment = m return n == 1 and l.grand == 'La Croisée' or n"))
    ok("effets privés réservés", rt.execute("return (PRIVES or 0) >= 40 or PRIVES"))
    ok("aperçu : tout se montre puis revient", rt.execute("NS.Fenetre('themes') SOURIS = { 960, 620 } AVANCE(6) local function v() for _, f in ipairs(CADRES) do if f.unite == 'player' and f.statut_ then return f.alpha end end end local a = v() local b = BIGILUAFenetre.voir b.scripts.OnMouseDown(b) AVANCE(1) local c = v() b.scripts.OnMouseUp(b) AVANCE(2) local d = v() BIGILUAFenetre:Hide() return a < .05 and c > .7 and d < .05 or a .. ' ' .. c .. ' ' .. d"))
    ok("fenêtre ouverte puis combat : objets de quête utilisables", rt.execute("SUIVI_ORDRE = { 1, 2, 3, 4 } FINIES = {} EV('QUEST_WATCH_LIST_CHANGED', 4) AVANCE(1) NS.Fenetre('themes') AVANCE(1) local o = BIGILUAObjetQuete1 local a = o.souris == false EV('PLAYER_REGEN_DISABLED') COMBAT = true AVANCE(1) local b = o.souris ~= false COMBAT = false EV('PLAYER_REGEN_ENABLED') BIGILUAFenetre:Hide() AVANCE(1) return a and b or tostring(a) .. tostring(b)"))
    ok("statut gardé sans le niveau", rt.execute("NS.db.cadreNiveau = false JCJ.player = true AVANCE(1.2) local s for _, f in ipairs(CADRES) do if f.unite == 'player' and f.statut_ then s = f.statut_ end end JCJ.player = nil NS.db.cadreNiveau = true return s:find('JcJ') and not s:find('^57') and true or s"))
    ok("informations gardées : aucune erreur", erreurs(rt))
elif partie == "options":
    rt = monte()
    ok("chaque page s'ouvre", rt.execute("for _, p in ipairs(NS.Catalogue()) do NS.Fenetre(p.cle) AVANCE(.05) if not BIGILUAFenetre.shown then return p.cle end end return true"))
    ok("chaque réglage : lu, changé, remis", rt.execute("""local n = 0
      for _, p in ipairs(NS.Catalogue()) do for _, o in ipairs(p) do
        if o.t == 'case' or o.t == 'curseur' or o.t == 'choix' or o.t == 'couleur' then
          local d = NS.DepartOption(o)
          if o.t ~= 'couleur' and not (o.t == 'case' and o.table) and d == nil then return p.cle .. '/' .. o.cle .. ' sans valeur de départ' end
          local v
          if o.t == 'case' then v = not NS.LitOption(o) elseif o.t == 'curseur' then v = o.maxi if d < o.mini or d > o.maxi then return o.cle .. ' hors bornes' end
          elseif o.t == 'choix' then local la = false for _, x in ipairs(o.valeurs) do if x[1] == d then la = true elseif not v then v = x[1] end end if not la then return o.cle .. ' : départ absent des choix' end
          else v = { .1, .2, .3 } end
          NS.EcritOption(o, v) if NS.LitOption(o) ~= v then return p.cle .. '/' .. o.cle .. ' non écrit' end
          NS.EcritOption(o, d) if NS.LitOption(o) ~= d and not (o.table and not NS.LitOption(o)) then return p.cle .. '/' .. o.cle .. ' non remis' end
          n = n + 1
        end end end NOMBRE = n return n > 120 or n .. ' réglages'"""))
    print("     ", rt.eval("NOMBRE"), "réglages dans", rt.eval("#NS.Catalogue()"), "pages")
    ok("remis à l'origine : profil vide", rt.execute("local r = {} for k, v in pairs(NS.profil) do if type(v) ~= 'table' and k ~= 'accent' then r[#r + 1] = k elseif type(v) == 'table' and next(v) then r[#r + 1] = k end end NS.db.accent = 'theme' return #r == 0 or table.concat(r, ' ')"))
    ok("recherche", rt.execute("NS.Fenetre('themes') NS.fenetre.cherche:SetText('portrait') AVANCE(.2) local n = 0 for _, f in ipairs(CADRES) do if f.texte == 'Portraits' and f:IsVisible() then n = n + 1 end end NS.fenetre.cherche:SetText('') return n >= 2 or n"))
    ok("changement en attente annoncé", rt.execute("NS.Fenetre('cadres') NS.db.cadreLarge = 400 NS.FenetreMaj() local a = NS.fenetre.pied.b.shown NS.db.cadreLarge = 270 NS.FenetreMaj() return a and not NS.fenetre.pied.b.shown"))
    ok("clic sur une case", rt.execute("NS.Fenetre('lames') for _, p in ipairs(NS.Catalogue()) do for _, o in ipairs(p.cle == 'lames' and p or {}) do if o.cle == 'lameTouches' then o.ligne.scripts.OnClick(o.ligne, 'LeftButton') local a = NS.db.lameTouches o.ligne.scripts.OnClick(o.ligne, 'RightButton') return a == false and NS.db.lameTouches == true end end end return 'absent'"))
    ok("aucune erreur", erreurs(rt))
elif partie == "themes":
    for t in ("encre", "braise", "brume", "legende"):
        rt = monte("BIGILUA_DB.theme = '%s'" % t); rt.execute(VIE); rt.execute("NS.Fenetre('themes') AVANCE(.3)")
        ok("thème " + t, erreurs(rt))
    # Toutes les options loin de leur départ, en une fois.
    X = "BIGILUA_DB.%s = %s "
    rt = monte("".join(X % k for k in {"accent": "'classe'", "forme": "'gelule'", "police": "'Figtree'", "tailleTextes": "1.2", "lueurs": "0", "decors": "'uni'", "lameLarge": "44", "lameHaut": "40", "cadreLarge": "260", "cadreVieHaut": "36", "cadreValeurs": "'actuel'", "cadreNombres": "'courts'", "cadrePortraits": "'aucun'", "cadreBuffs": "false", "cadreDebuffs": "false", "cadreIncante": "false", "cadreSortCible": "false", "cadreDanger": "false", "groupeSens": "'ligne'", "groupePortraits": "false", "groupeDebuffs": "0", "groupeBuffs": "0", "raidSens": "'lignes'", "raidPortraits": "false", "plaqueDebuffs": "0", "plaqueBuffs": "0", "compteurLignes": "12", "erreurs": "'aucun'", "anims": "false", "experience": "false", "discussionTaille": "18"}.items()))
    rt.execute(VIE)
    ok("options extrêmes ensemble", erreurs(rt))
else:
    M = ["lames", "roue", "cadres", "groupe et raid", "plaques de nom", "procs", "compteur", "postures et familier", "quêtes", "moments", "menu et sacs", "lanceur", "carte", "sacs", "personnage", "pause", "journal", "messages", "contrôle", "rythme", "jauges", "usure", "tirages", "vols", "veille"]
    k = int(partie[-1]) - 1
    for m in M[k::3]:
        rt = monte("BIGILUA_DB.eteints = { ['%s'] = true }" % m); rt.execute(VIE)
        rt.execute("for _, k in ipairs({ 'C', 'N', 'L', 'B' }) do local b = _G[TOUCHES[k] or ''] if b and b.scripts.OnClick then b.scripts.OnClick(b) AVANCE(.2) end end NS.Fenetre('disposition') AVANCE(.2) BIGILUAFenetre:Hide() NS.Deplacer() AVANCE(.2)")
        ok("module éteint : " + m, erreurs(rt))
sys.exit(1 if ko else 0)
