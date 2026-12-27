local _, B = ...
-- Guides suivis sans aucune application : montée en niveau, métiers, quêtes de classe, réputations, collections.
-- Les guides, comprimés, sont dans le dossier Guides ; chacun n'est ouvert que s'il sert. Ce fichier lit le personnage, choisit, suit et vise ;
-- GuidesPanneau.lua affiche l'étape en jeu, GuidesPage.lua la liste.
local G = {}
B.Guides = G
local connu = B.Connu
local floor, max, min, sqrt, ceil = math.floor, math.max, math.min, math.sqrt, math.ceil
local function lu(f, ...) if not f then return nil end local ok, v = pcall(f, ...) if ok and connu(v) then return v end end
local function champ(t, k) local v = type(t) == "table" and t[k] if connu(v) then return v end end
local function ouvre(s) -- texte compressé -> table
  local ok, t = pcall(C_EncodingUtil.DecompressString, s, Enum.CompressionMethod.Zlib)
  local f = ok and t and loadstring(t)
  if f then return f() end
end

local D, liste, index, tous -- données chargées, catalogue de ce personnage, catalogue par identifiant
local garde -- ce qui est gardé d'une partie à l'autre, par personnage
local perso, sale = {}, {} -- lectures du personnage, et ce qui est à relire
local plan, etat, but, via -- guide suivi, étape en cours, point visé, transport conseillé
local net, reseau

-- Personnage ------------------------------------------------------------------------
local function moi()
  local race = select(2, UnitRace("player")) or ""
  if race:find("Skyborne") then race = "Skyborne" end
  local camp = UnitFactionGroup("player")
  return camp == "Horde" and "H" or camp == "Alliance" and "A" or "", race, (select(2, UnitClass("player"))) or ""
end
local function sauvegarde()
  if garde then return garde end
  local d = BIGILUA_DB
  if type(d.guides) ~= "table" then d.guides = {} end
  local cle = B.CleProfil()
  if type(d.guides[cle]) ~= "table" then d.guides[cle] = {} end
  garde = d.guides[cle]
  for _, k in ipairs({ "guideRuns", "taxiMaps", "professions", "cibles", "formes" }) do if type(garde[k]) ~= "table" then garde[k] = {} end end
  return garde
end
-- BigiTools relève les mêmes choses : ses relevés complètent ceux d'ici, sans rien y écrire.
local function voisin(k) local t = BigiToolsDB and BigiToolsKey and type(BigiToolsDB.chars) == "table" and BigiToolsDB.chars[BigiToolsKey] return type(t) == "table" and type(t[k]) == "table" and t[k] or {} end

local lit = {}
function lit.skills()
  local l, vus = {}, {}
  local function ajoute(id, nom, rang, maxi) if id and not vus[id] then vus[id] = true l[#l + 1] = { id = id, name = nom, rank = rang, max = maxi } end end
  local m = { GetProfessions() }
  for k = 1, 7 do if m[k] then local nom, _, rang, maxi, _, _, ligne = GetProfessionInfo(m[k]) if connu(nom) and nom then ajoute(ligne, nom, rang, maxi) end end end
  local S = C_SkillInfo
  for i = 1, S and lu(S.GetNumSkillLines) or 0 do
    local d = lu(S.GetSkillLineInfo, i)
    if d and not champ(d, "isHeader") then ajoute(champ(d, "skillID"), champ(d, "name"), champ(d, "rank"), champ(d, "maxRank")) end
  end
  l[#l + 1] = { name = "*" } -- recettes apprises hors de la fenêtre du métier
  perso.skills = l
end
function lit.spells()
  local l, S = {}, C_SpellBook
  local futur = Enum.SpellBookItemType and Enum.SpellBookItemType.FutureSpell or 2 -- rang pas encore appris
  local banque = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
  for i = 1, S and lu(S.GetNumSpellBookSkillLines) or 0 do
    local d = lu(S.GetSpellBookSkillLineInfo, i)
    local a, n = champ(d, "itemIndexOffset"), champ(d, "numSpellBookItems")
    if a and n and not champ(d, "shouldHide") then
      for k = a + 1, a + n do local s = lu(S.GetSpellBookItemInfo, k, banque) local id = champ(s, "spellID") if id and not champ(s, "isOffSpec") and champ(s, "itemType") ~= futur then l[#l + 1] = { id = id, name = champ(s, "name") } end end
    end
  end
  perso.spells = l
end
function lit.reputations()
  local l, R = {}, C_Reputation
  for i = 1, R and lu(R.GetNumFactions) or 0 do
    local d = lu(R.GetFactionDataByIndex, i)
    local id = champ(d, "factionID")
    if id then l[#l + 1] = { id = id, reaction = champ(d, "reaction") } end
  end
  -- Une faction repliée dans la fenêtre du jeu garde sa dernière valeur.
  local la = {} for _, x in ipairs(l) do la[x.id] = true end
  for _, x in ipairs(perso.reputations or {}) do if not la[x.id] then l[#l + 1] = x end end
  perso.reputations = l
end
function lit.professions()
  local t = {}
  for _, source in ipairs({ voisin("professions"), garde.professions }) do
    for nom, p in pairs(source) do
      local r = {}
      for _, x in ipairs(t[nom] and t[nom].recipes or {}) do r[#r + 1] = x end
      for _, x in ipairs(type(p) == "table" and p.recipes or {}) do r[#r + 1] = x end
      t[nom] = { recipes = r }
    end
  end
  perso.professions = t
end
function lit.taxiMaps()
  local t = {}
  for _, source in ipairs({ voisin("taxiMaps"), garde.taxiMaps }) do for c, l in pairs(source) do t[c .. "#" .. tostring(source)] = l end end
  perso.taxiMaps = t
  -- Vols, bateaux, zeppelins, portails et pierre de foyer, limités à ce que ce personnage peut prendre.
  if not reseau then return end
  local camp, race = moi()
  local base = reseau[camp .. (race == "Skyborne" and "S" or "")] or reseau[camp]
  if not base then return end
  local connus, sorts = {}, {}
  for _, l in pairs(t) do for _, id in ipairs(type(l) == "table" and l or {}) do connus[id] = true end end
  for _, s in ipairs(perso.spells or {}) do if s.name then sorts[s.name] = true end end
  net = net or {}
  net.n, net.e, net.tp, net.isle, net.hs = {}, {}, {}, base.isle, nil
  for i, n in ipairs(base.n) do net.n[i] = n end
  for _, e in ipairs(base.e) do
    local a, b = base.n[e[1]], base.n[e[2]]
    if e[4] ~= "vol" or connus[a.t] and connus[b.t] then net.e[#net.e + 1] = e end
  end
  for _, x in ipairs(base.tp or {}) do if sorts[x[2]] then net.tp[#net.tp + 1] = x end end
  local lieu = lu(GetBindLocation)
  local au = lieu and base.au[lieu]
  if au then
    local r = base.isle
    net.n[#net.n + 1] = { c = au[1], X = au[2], Y = au[3], n = lieu, i = r and au[1] == r[1] and au[2] > r[2] and au[2] < r[4] and au[3] > r[3] and au[3] < r[5] and 1 or nil }
    net.hs = #net.n
  end
end
local ORDRE = { "skills", "spells", "reputations", "professions", "taxiMaps" }
local function relit() for _, k in ipairs(ORDRE) do if sale[k] then sale[k] = nil lit[k]() end end end
local function salit(...) for _, k in ipairs({ ... }) do sale[k] = true end end

-- Chargement ------------------------------------------------------------------------
function G.Charge()
  if D then relit() return true end
  local d = BIGILUA_Guides
  if type(d) ~= "table" or d.format ~= 1 or not d.moteur then return false end
  tous = ouvre(d.liste)
  if not tous then return false end
  reseau = ouvre(d.transports)
  sauvegarde()
  d.liste, d.transports, d.perso = nil, nil, perso
  perso.guideRuns = garde.guideRuns
  liste, index = {}, {}
  local camp, race, classe = moi()
  local cle = " " .. camp .. race .. classe .. " "
  for _, c in ipairs(tous) do
    index[c.id] = c
    if (not c.f or c.f == camp) and (not c.k or (" " .. c.k .. " "):find(cle, 1, true)) then c.ici = true liste[#liste + 1] = c end
  end
  D = d
  salit(unpack(ORDRE)) relit()
  return true
end
function G.Liste() return liste or {} end
function G.Fiche(id) return index and index[id] end
function G.Tranche(c) if not c.a then return nil end if not c.b or c.a == c.b then return tostring(c.a) end return c.a .. "-" .. c.b end

-- Niveau de métier visé : les tranches au-dessus ne sont pas montrées.
local function borne(p)
  if not p.metier then return p end
  local cible, l = sauvegarde().cibles[p.id] or 300, {}
  p.tout = p.tout or p.steps
  for _, s in ipairs(p.tout) do if not s.sf or s.sf < cible then l[#l + 1] = s end end
  if #l > 0 then p.steps, p.first = l, nil end
  return p
end
-- Un guide écrit pour toutes les races et classes : ne garder que les étapes de ce personnage.
local dernier
function G.Ouvre(id)
  if plan and plan.id == id then return plan end
  if dernier and dernier.id == id then return dernier end
  if not G.Charge() or not D.g[id] then return nil end
  local d = ouvre(D.g[id])
  local camp, race, classe = moi()
  local v = d and d.v[camp .. race .. classe]
  if not v then return nil end
  local function a(l) for _, x in ipairs(l) do if x == v then return true end end end
  local p = { id = d.id, title = d.title, quests = d.quests, metier = d.metier, steps = {}, ek = {}, known = true, nx = d.nx[v] ~= "" and d.nx[v] or nil }
  for _, s in ipairs(d.steps) do if s.s then if a(s.v) then p.steps[#p.steps + 1] = s.s end else p.steps[#p.steps + 1] = s end end
  for _, e in ipairs(d.ek) do if a(e.v) then p.ek = e.e end end
  -- Étapes retenues par numéro : un guide dont les étapes ont changé repart de l'état du jeu.
  local s, forme = sauvegarde(), #d.steps .. ":" .. tostring(p.steps[#p.steps] and p.steps[#p.steps].i)
  if s.guideRuns[id] and s.formes[id] ~= forme then s.guideRuns[id] = nil end
  s.formes[id] = forme
  dernier = borne(p)
  return p
end
-- Le texte d'une étape, en une ligne ; « tout » : chaque consigne sur la sienne.
function G.Texte(st, tout)
  local l, vus = {}, {}
  for _, x in ipairs(st.a or {}) do if x.x and x.x ~= "" and not x.info and not vus[x.x] then vus[x.x] = true l[#l + 1] = x.x end end
  if #l == 0 then l[1] = st.gx or st.n and st.n[1] or st.z and "Aller : " .. st.z or "Aller au point indiqué" end
  return tout and l or table.concat(l, " · ")
end

-- Suggestions -----------------------------------------------------------------------
-- Même barème que l'application : niveau, quêtes déjà faites ou en cours, zone de départ de la race, rythme.
function G.Suggestions()
  local niveau, _, race = UnitLevel("player"), moi()
  local l = {}
  for _, c in ipairs(liste or {}) do
    if c.c == "pex" then
      local a, b, finies, encours = c.a or 1, c.b or 60, 0, 0
      for _, q in ipairs(c.q or {}) do
        if C_QuestLog.IsQuestFlaggedCompleted(q) then finies = finies + 1 elseif C_QuestLog.IsOnQuest(q) then encours = encours + 1 end
      end
      local part = c.q and #c.q > 0 and finies / #c.q or 0
      local s = niveau >= a - 1 and niveau <= b and 50 or -min(40, math.abs(niveau - (niveau < a and a or b)) * 8)
      s = s + encours * 6 - part * 60 - (part > .9 and 100 or 0)
      if c.s == "RestedXP" and not c.d then s = s + 8 end
      local natif
      if c.r then natif = false for _, r in ipairs(c.r) do if r == race then natif = true end end end
      if c.non then s = s - 25 elseif natif ~= nil then s = s + (natif and 28 or -30) end
      if c.d then s = s - 15 end
      if c.lph then s = s + max(-8, min(12, (c.lph - 1) * 10)) end
      l[#l + 1] = { c = c, s = s, part = part }
    end
  end
  table.sort(l, function(x, y) if x.s ~= y.s then return x.s > y.s end return x.c.id < y.c.id end)
  local r = {}
  for _, x in ipairs(l) do if #r < 6 and x.s > 0 and x.part <= .9 then r[#r + 1] = x.c end end
  return r
end
-- Métiers du personnage, avec leur guide.
function G.Metiers()
  local rangs, r = {}, {}
  for _, s in ipairs(perso.skills or {}) do if s.id then rangs[s.id] = s end end
  for _, c in ipairs(liste or {}) do if c.c == "metier" and c.sk and rangs[c.sk] and (rangs[c.sk].rank or 0) < 300 then r[#r + 1] = c end end
  return r, rangs
end

-- Achats d'un métier jusqu'au niveau choisi : ce qu'un objet fabriqué sert ensuite, et ce qui est déjà en sac ou en banque, est déduit.
function G.Cible(id) return sauvegarde().cibles[id] or 300 end
function G.MetCible(id, n) sauvegarde().cibles[id] = n ~= 300 and n or nil if plan and plan.id == id then G.Suit(id, true) elseif dernier and dernier.id == id then borne(dernier) end end
function G.Achats(p, cible)
  local m = p and p.metier
  if not m or not m.cr then return nil end
  local rang = 0
  for _, s in ipairs(perso.skills or {}) do if s.id == m.sk then rang = s.rank or 0 end end
  local stock, besoin, ordre = {}, {}, {}
  local function en(id) if not stock[id] then stock[id] = lu(C_Item.GetItemCount, id, true) or 0 end return stock[id] end
  for _, r in ipairs(m.cr) do
    if r.t > rang and r.f < cible then
      local part = r.t > r.f and max(0, min(1, (min(r.t, cible) - max(r.f, rang)) / (r.t - r.f))) or 1
      local fois = ceil(r.n * part - 1e-6)
      for i = 1, #r.rg, 2 do
        local id, n = r.rg[i], r.rg[i + 1] * fois
        local pris = min(en(id), n)
        stock[id] = stock[id] - pris
        if not besoin[id] then besoin[id] = 0 ordre[#ordre + 1] = id end
        besoin[id] = besoin[id] + n - pris
      end
      if r.it then stock[r.it] = en(r.it) + fois * (r.y or 1) end
    end
  end
  local l = {}
  for _, id in ipairs(ordre) do if besoin[id] > 0 then l[#l + 1] = { id = id, n = besoin[id], nom = lu(C_Item.GetItemNameByID, id) or m.noms[id] or "?" } end end
  return l, rang
end

-- Suivi -----------------------------------------------------------------------------
local attente = 0 -- secondes avant la prochaine lecture
local pret = true -- faux pendant un chargement : journal et niveau y sont vides, une étape serait validée à tort
local function trace(t) if BigiUI and BigiUI.Trace then BigiUI.Trace("guide", t) end end
local signature
local function range() if BigiToolsGuide and BigiToolsGuide.Refresh then pcall(BigiToolsGuide.Refresh) end end -- la flèche de BigiTools s'efface ou revient
-- Guide choisi dans l'application BigiTools pour ce personnage : il passe avant ceux d'ici, sinon deux guides avancent chacun de leur côté
-- et les corrections faites dans l'application ne se voient pas. Éteint dans les options de BigiTools ou terminé, il laisse la place.
function G.Appli()
  local S = BigiToolsSteps
  local p = S and S.Plan and lu(S.Plan)
  if type(p) ~= "table" then return nil end
  -- malgre : guide de l'application terminé, après lequel un guide d'ici a été choisi. Choisi de nouveau dans l'application, il compte encore.
  local cle = table.concat({ tostring(p.id or p.title), tostring(p.ch), tostring(p.at) }, " ")
  if sauvegarde().malgre == cle then return nil end
  local fini = BigiToolsGuideFini and BigiToolsGuideFini()
  if fini or type(BigiToolsDB) == "table" and BigiToolsDB.noGuide then return nil, fini and cle or nil end
  return p.title or "guide en cours"
end
local function cede() local appli = G.Appli() G.Arrete() B.Avis("Guide suivi dans BigiTools : " .. tostring(appli)) end
function G.Suit(id, muet)
  local appli, fini = G.Appli()
  if appli then
    if not muet then B.Avis("Guide suivi dans BigiTools : " .. appli) end
    return false
  end
  local p = G.Ouvre(id)
  if not p then return false end
  borne(p)
  plan, etat, but, via, signature = p, nil, nil, nil, nil
  relit()
  D.moteur.Suit(p, net)
  garde.malgre = fini or garde.malgre
  garde.guideCurrent = id
  attente = 0
  -- Un seul guide à la fois sur la carte : l'itinéraire de BigiTools attend.
  if BigiUI and BigiUI.Trace then BigiUI.Trace("bigitools") end
  range()
  G.Change()
  return true
end
function G.Arrete()
  if not plan then return end
  D.moteur.Suit(nil)
  dernier = plan
  plan, etat, but, via, signature = nil, nil, nil, nil, nil
  garde.guideCurrent, garde.malgre = nil, nil
  trace()
  range()
  G.Change()
end
function G.Actif() return plan ~= nil end
function G.Plan() return plan end
function G.Etat() return etat end
function G.But() return but, via end
function G.Commence(id) return garde and type(garde.guideRuns[id]) == "table" and next(garde.guideRuns[id].done or {}) ~= nil end
function G.Faite(st) return plan and D.moteur.Faite(st) end
function G.Fait() if plan then D.moteur.Done() G.Lis() end end
function G.Retour() if plan and D.moteur.Back() then G.Lis() end end
function G.Aller(id, i) if (plan and plan.id == id) or G.Suit(id) then D.moteur.Aller(i) G.Lis() end end
function G.Recommence(id) sauvegarde().guideRuns[id] = nil if plan and plan.id == id then G.Suit(id, true) G.Lis() end end

local function ici()
  local x, y, _, c = UnitPosition("player")
  if connu(x) and connu(y) and connu(c) and x and y and c then return x, y, c end
end
-- Fantôme : le corps passe avant l'étape. Ni pierre de foyer ni vol dans cet état.
local function corps()
  if not (UnitIsGhost and UnitIsGhost("player")) then return end
  local m = lu(C_Map.GetBestMapForUnit, "player")
  local p = m and lu(C_DeathInfo.GetCorpseMapPosition, m)
  if not p then return end
  local c, w = C_Map.GetWorldPosFromMapPos(m, p)
  if connu(c) and c and w then local x, y = w:GetXY() return { c = c, X = x, Y = y, r = 15 } end
end
-- Point à viser : l'étape, ou la première étape du trajet le plus rapide quand elle est loin.
local viaCle, viaA, viaPour, viaDoute
local function vise(x, y, c)
  local t = etat and etat.target
  but = nil
  local mort = x and etat and corps()
  if mort then
    via, viaCle = nil, nil
    if mort.c == c then but = { c = c, x = mort.X, y = mort.Y, r = mort.r, nom = "Votre corps", mort = true, pts = B.Chemin and B.Chemin(x, y, c, mort.X, mort.Y) or nil } end
    return
  end
  if not t or not x then via = nil return end
  local sans = c == t.c and B.CheminImpasse and B.CheminImpasse(x, y, c, t.X, t.Y)
  if c ~= t.c or sans or (x - t.X) ^ 2 + (y - t.Y) ^ 2 > 360000 then
    local cle = t.c .. ":" .. t.X .. ":" .. t.Y
    if sans then cle = cle .. ":sans" end
    if viaCle ~= cle or not viaA or GetTime() - viaA > 3 then
      viaCle, viaA = cle, GetTime()
      local ok, v = pcall(D.moteur.Via, { c = c, X = x, Y = y }, t, nil, sans)
      v = ok and v or nil
      -- Même trajet demandé : une autre première étape doit sortir deux fois de suite, sinon la direction oscille en marchant.
      local autre = v and via and viaPour == cle and (v.c ~= via.c or (v.X or 0) ~= (via.X or 0) or (v.Y or 0) ~= (via.Y or 0))
      if autre and not viaDoute and (via.X or 0) ~= 0 and (x - via.X) ^ 2 + (y - via.Y) ^ 2 > 900 then viaDoute = true
      else via, viaPour, viaDoute = v, cle, nil end
    end
  else via, viaCle = nil, nil end
  if via and via.now then return end
  local nom = via and via.text or etat.lines[1] and etat.lines[1].text
  if via then t = { c = via.c, X = via.X, Y = via.Y, r = 15 } end
  if t.c ~= c then return end
  but = { c = c, x = t.X, y = t.Y, r = t.r or 8, nom = nom, pts = B.Chemin and B.Chemin(x, y, c, t.X, t.Y) or nil }
end
local echec
function G.Lis(rang)
  if not plan or not pret then return end
  relit()
  local x, y, c = ici()
  local ok, r = pcall(D.moteur.Tick, GetTime(), x and { c = c, X = x, Y = y } or nil)
  if not ok then if echec ~= r then echec = r B.Note("guide", tostring(r)) end return end
  local avant = etat
  etat = r
  if r and r.finished then
    local suite = plan.nx and index[plan.nx]
    if suite and suite.ici then
      if B.Avis then B.Avis("Guide terminé. La suite : " .. suite.t) end
      -- Des guides déjà faits se passent à la suite, cinq au plus par lecture.
      if G.Suit(suite.id, true) and (rang or 1) < 5 then return G.Lis((rang or 1) + 1) end
      return
    end
  end
  vise(x, y, c)
  -- La carte reçoit l'itinéraire quand il change.
  local s = but and table.concat({ but.c, but.x, but.y, tostring(but.pts), but.nom or "", tostring(etat.mz) }, "|") or ""
  if s ~= signature then
    signature = s
    if but then
      local points = {}
      for _, m in ipairs(not via and not but.mort and etat.mz or {}) do for _, v in ipairs(m.p) do points[#points + 1] = v end end
      trace({ c = but.c, pts = but.pts or {}, points = points[1] and points or nil, but = { but.x, but.y, but.nom }, couleur = B.OR })
    else trace() end
  end
  if not avant or not r or avant.i ~= r.i or avant.finished ~= r.finished then G.Change() end
end
-- Qui affiche le guide s'abonne ici.
local abonnes = {}
function G.Abonne(f) abonnes[#abonnes + 1] = f end
function G.Change() for _, f in ipairs(abonnes) do f() end end
-- La direction à suivre et la distance restante, chemin compris.
local AVANCES = { 22, 12, 6, 3 }
function G.Cap(vers)
  local x, y, c = ici()
  local b = vers or but
  if not b or not x or c ~= b.c then return nil end
  local p, droit = b.pts, sqrt((b.x - x) ^ 2 + (b.y - y) ^ 2)
  -- Au pied d'une tour, la cible est tout près à plat mais plus haut : le chemin compte jusqu'au bout.
  local z = p and BigiToolsNav and BigiToolsNav.etage and BigiToolsNav.etage(c, x, y, p)
  local fin = z and p[#p] and p[#p][3]
  -- les derniers mètres, tout droit ; mais pas à travers un mur
  local mur = false
  if p and droit <= 25 and droit > 4 and BigiToolsNav and BigiToolsNav.vue then local ok, vu = pcall(BigiToolsNav.vue, c, x, y, b.x, b.y, fin, true) mur = ok and not vu end
  if p and #p > 1 and (droit > 25 or mur or fin and math.abs(fin - z) >= 5) then
    local k, m, reel, px, py = nil, math.huge, math.huge, nil, nil
    for i = 2, #p do
      local ax, ay, dx, dy = p[i - 1][1], p[i - 1][2], p[i][1] - p[i - 1][1], p[i][2] - p[i - 1][2]
      local l = dx * dx + dy * dy
      local s = l > 0 and max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / l)) or 0
      local d = (ax + dx * s - x) ^ 2 + (ay + dy * s - y) ^ 2
      local brut, za, zb = d, p[i - 1][3], p[i][3]
      if z and za and zb then d = (sqrt(d) + 3 * max(0, math.abs(za + (zb - za) * s - z) - 3)) ^ 2 end -- rampe au-dessus d'elle-même
      if d < m then k, m, reel, px, py = i, d, brut, ax + dx * s, ay + dy * s end
    end
    m = reel
    if B.CheminMur then B.CheminMur(p, c, x, y, px, py, m) end
    if m < 3600 then
      local reste, qx, qy = sqrt(m), px, py
      for i = k, #p do reste, px, py = reste + sqrt((p[i][1] - px) ^ 2 + (p[i][2] - py) ^ 2), p[i][1], p[i][2] end
      -- Le point visé : vingt-deux mètres plus loin sur le chemin, moins quand un mur le cache.
      local vx, vy
      for _, avance in ipairs(AVANCES) do
        vx, vy, px, py = nil, nil, qx, qy
        for i = k, #p do
          local l = sqrt((p[i][1] - px) ^ 2 + (p[i][2] - py) ^ 2)
          if avance <= l then vx, vy = px + (p[i][1] - px) * avance / l, py + (p[i][2] - py) * avance / l break end
          avance, px, py = avance - l, p[i][1], p[i][2]
        end
        vx, vy = vx or b.x, vy or b.y
        local ok, vu = true, true
        if BigiToolsNav and BigiToolsNav.vue then ok, vu = pcall(BigiToolsNav.vue, c, x, y, vx, vy, nil, true) end
        if not ok or vu then break end
      end
      return vx, vy, reste, x, y
    end
    if B.CheminLoin then B.CheminLoin(p) end -- chemin quitté : un autre se calcule d'ici
  end
  return b.x, b.y, droit, x, y
end

B.modules[#B.modules + 1] = { "guides", function()
  sauvegarde()
  local e = CreateFrame("Frame")
  local function charge(v) pret = v if v then attente = 0 end end
  for _, n in ipairs({ "PLAYER_ENTERING_WORLD", "LOADING_SCREEN_ENABLED", "LOADING_SCREEN_DISABLED", "QUEST_TURNED_IN", "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "SPELLS_CHANGED", "UPDATE_FACTION",
    "HEARTHSTONE_BOUND", "NEW_RECIPE_LEARNED", "TRADE_SKILL_LIST_UPDATE", "TAXIMAP_OPENED", "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "PLAYER_MONEY" }) do pcall(e.RegisterEvent, e, n) end
  local passage = 0
  local function reprend()
    charge(false)
    passage = passage + 1
    local moi_ = passage
    C_Timer.After(3, B.Garde("guides, reprise", function()
      if moi_ ~= passage then return end
      charge(true)
      -- L'avancée du guide d'ici est gardée : il se reprend depuis la page des guides.
      if garde.guideCurrent and G.Appli() then if plan then cede() else garde.guideCurrent = nil B.Avis("Guide suivi dans BigiTools : " .. G.Appli()) end return end
      if not plan and garde.guideCurrent then G.Suit(garde.guideCurrent, true) end
    end))
  end
  reprend() -- connexion en combat : les modules démarrent après l'entrée en jeu
  e:SetScript("OnEvent", B.Garde("guides", function(_, n, a, b)
    if n == "LOADING_SCREEN_ENABLED" then charge(false) return end
    if n == "PLAYER_ENTERING_WORLD" or n == "LOADING_SCREEN_DISABLED" then reprend() return end
    if n == "TAXIMAP_OPENED" then
      -- Seule la carte d'un maître de vol dit quels vols ce personnage connaît.
      C_Timer.After(.3, B.Garde("vols connus", function()
        local carte = lu(GetTaxiMapID)
        local E, ids = Enum.FlightPathState, {}
        for _, x in ipairs(carte and C_TaxiMap and lu(C_TaxiMap.GetAllTaxiNodes, carte) or {}) do
          local id, s = champ(x, "nodeID"), champ(x, "state")
          if id and s and (s == (E and E.Current or 0) or s == (E and E.Reachable or 1)) then ids[#ids + 1] = id end
        end
        if #ids > 0 then garde.taxiMaps[tostring(carte)] = ids salit("taxiMaps") end
      end))
      return
    end
    if n == "TRADE_SKILL_LIST_UPDATE" then
      local T = C_TradeSkillUI
      if not T or lu(T.IsTradeSkillLinked) or lu(T.IsTradeSkillGuild) or lu(T.IsNPCCrafting) then return end
      local p = lu(T.GetBaseProfessionInfo)
      local nom, l = champ(p, "professionName"), {}
      if not nom or nom == "" then return end
      for _, id in ipairs(lu(T.GetAllRecipeIDs) or {}) do
        local r = lu(T.GetRecipeInfo, id)
        if champ(r, "learned") then local s = lu(T.GetRecipeOutputItemData, id) l[#l + 1] = { id = id, itemID = champ(s, "itemID") } end
      end
      if #l > 0 then garde.professions[nom] = { recipes = l } salit("professions") end
      return
    end
    if n == "NEW_RECIPE_LEARNED" then
      if connu(a) and a then
        local p = garde.professions["*"] or { recipes = {} }
        garde.professions["*"] = p
        p.recipes[#p.recipes + 1] = { id = a }
        salit("professions")
      end
    elseif n == "QUEST_TURNED_IN" then if plan and connu(a) then D.moteur.TurnedIn(a) end
    elseif n == "QUEST_ACCEPTED" then local q = b or a if plan and connu(q) then D.moteur.Accepted(q) end
    elseif n == "SKILL_LINES_CHANGED" then salit("skills")
    elseif n == "SPELLS_CHANGED" then salit("spells", "taxiMaps")
    elseif n == "UPDATE_FACTION" then salit("reputations")
    elseif n == "HEARTHSTONE_BOUND" then salit("taxiMaps") end
    if attente > .15 then attente = .15 end
  end))
  e:SetScript("OnUpdate", B.Garde("guides, suivi", function(_, dt)
    if not plan then return end
    if B.CheminAvance and not B.db.trainee then B.CheminAvance() end
    attente = attente - dt
    if attente <= 0 then
      attente = InCombatLockdown() and 1 or .5
      if G.Appli() then cede() else G.Lis() end
    end
  end))
end }
-- Vrai quand BigiUI suit son propre guide : BigiTools range alors sa flèche.
if BigiUI then function BigiUI.GuideActif() return plan ~= nil end end
-- Sans la page (guides ou fenêtres de BigiUI désactivés), le dire ; GuidesPage.lua remplace cette fonction.
function B.PageGuides() B.Avis(B.Eteint("guides") and "Guides désactivés dans les réglages." or "La page des guides demande les fenêtres BigiUI, à activer dans les réglages.") end
