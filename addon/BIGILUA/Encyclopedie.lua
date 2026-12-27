local _, B = ...
-- Encyclopédie : objets, créatures, objets du monde et quêtes, avec leurs liens. Les données sont dans l'addon BIGILUA_Encyclopedie,
-- chargé au premier usage (outils/encyclopedie.py). Une fiche n'est découpée qu'à l'ouverture : le reste tient en quelques longs textes.
local connu = B.Connu
local E = {}
B.Ency = E
local base, ouZone, erreur
local GENRES = { "objet", "creature", "quete", "chose" }

function E.Charge()
  if base then return true end
  if BIGILUA_ENCYCLOPEDIE then base = BIGILUA_ENCYCLOPEDIE return true end
  if InCombatLockdown() or erreur then return false, erreur end
  local ok, pourquoi = C_AddOns.LoadAddOn("BIGILUA_Encyclopedie")
  base = ok and BIGILUA_ENCYCLOPEDIE or nil
  if not base then erreur = pourquoi or "MISSING" B.Note("encyclopédie", "données absentes : " .. tostring(erreur)) end
  return base ~= nil, erreur
end
function E.Prete() return base ~= nil end
local function decoupe(l) local t = {} for x in (l .. "|"):gmatch("([^|]*)|") do t[#t + 1] = x end return t end
local function nombres(s) local t = {} for x in (s or ""):gmatch("%d+") do t[#t + 1] = tonumber(x) end return t end
-- Ligne d'une fiche : recherche par moitiés du groupe, puis du numéro dans le groupe.
local function ligne(genre, id)
  local l = base and base[genre]
  if not l or not id then return end
  local a, b = 1, #l
  while a < b do local m = math.ceil((a + b) / 2) if l[m][1] <= id then a = m else b = m - 1 end end
  local s = l[a] and l[a][2]
  local _, i = (s or ""):find("\n" .. id .. "|", 1, true)
  if i then return s:sub(i + 1, s:find("\n", i, true) - 1) end
end
function E.Nom(genre, id) local l = ligne(genre, id) return l and l:match("^[^|]*") end
local function bouts(s) local a, b, c = (s or ""):match("^([^/]*)/([^/]*)/(.*)$") return { creature = nombres(a), chose = nombres(b), objet = nombres(c) } end
local function lieux(s)
  local t = {}
  for z, p in (s or ""):gmatch("(%-?%d+):([^/]*)") do
    local l = {} for x, y in p:gmatch("([%d%.]+),([%d%.]+)") do l[#l + 1] = { tonumber(x), tonumber(y) } end
    t[#t + 1] = { z = tonumber(z), p = l }
  end
  return t
end
local LIT = {
  objet = function(f) return { nom = f[1], q = tonumber(f[2]) or 1, ilvl = tonumber(f[3]), niv = tonumber(f[4]), classe = f[5], prix = tonumber(f[6]), depouille = nombres(f[7]), dans = nombres(f[8]), sacs = nombres(f[9]), vendeurs = nombres(f[10]), gain = nombres(f[11]), sert = nombres(f[12]), commence = tonumber(f[13]) } end,
  creature = function(f) return { nom = f[1], titre = f[2], bas = tonumber(f[3]) or 0, haut = tonumber(f[4]) or 0, rang = tonumber(f[5]) or 0, camp = f[6], role = tonumber(f[7]) or 0, lieux = lieux(f[8]), vend = nombres(f[9]), donne = nombres(f[10]), debute = nombres(f[11]), finit = nombres(f[12]) } end,
  chose = function(f) return { nom = f[1], lieux = lieux(f[2]), contient = nombres(f[3]), debute = nombres(f[4]), finit = nombres(f[5]) } end,
  quete = function(f) return { nom = f[1], niv = tonumber(f[2]) or 0, mini = tonumber(f[3]) or 0, zone = tonumber(f[4]) or 0, races = tonumber(f[5]) or 0, classes = tonumber(f[6]) or 0, debut = bouts(f[7]), fin = bouts(f[8]), avant = nombres(f[9]), avantTous = nombres(f[10]), apres = tonumber(f[11]), sauf = nombres(f[12]), tuer = nombres(f[13]), toucher = nombres(f[14]), porter = nombres(f[15]), repete = f[16] == "1", condition = f[17] == "1", texte = f[18] or "", gains = nombres(f[19]) } end,
}
function E.Fiche(genre, id)
  local l = ligne(genre, id)
  if not l then return end
  local d = LIT[genre](decoupe(l)) d.genre, d.id = genre, id
  return d
end
-- Nom d'une zone, et sa carte. Une grotte ou un hameau rend la carte de la zone qui l'entoure.
function E.Zone(z)
  local x = base and base.zones[z]
  if not x then return nil end
  local m, p = x[1], x[3]
  while m == 0 and p and base.zones[p] do m, p = base.zones[p][1], base.zones[p][3] end
  return x[2], m ~= 0 and m or nil
end
local function zonesDe(carte)
  if not ouZone then ouZone = {} for z, x in pairs(base.zones) do if x[1] ~= 0 then ouZone[x[1]] = z end end end
  return ouZone[carte]
end

-- Recherche ------------------------------------------------------------------------------
-- Tous les mots doivent être dans le nom. D'abord le nom exact, puis ceux qui commencent ainsi, puis un mot qui commence ainsi.
function E.Cherche(texte, genre, maxi)
  local s = B.Pli(texte):gsub("|", " "):gsub("^%s+", ""):gsub("%s+$", ""):gsub("’", "'")
  local r = {}
  if not base or #s < 2 then return r end
  local mots, long = {}, "" for m in s:gmatch("%S+") do mots[#mots + 1] = m if #m > #long then long = m end end
  for _, g in ipairs(genre and { genre } or GENRES) do
    local noms, i, n = base["noms_" .. g], 1, 0
    while n < 400 do
      local a = noms:find(long, i, true)
      if not a then break end
      -- Début de la ligne : jamais loin en arrière.
      local de = a while noms:byte(de - 1) ~= 10 do de = de - 1 end
      local fin = noms:find("\n", a, true) or #noms + 1
      local nom, id = noms:sub(de, fin - 1):match("^(.*)|(%d+)$")
      local ok = nom ~= nil
      if ok then for _, m in ipairs(mots) do if not nom:find(m, 1, true) then ok = false break end end end
      if ok then
        n = n + 1
        local rang = nom == s and 0 or nom:sub(1, #s) == s and 1 or (" " .. nom):gsub("['%-]", " "):find(" " .. s, 1, true) and 2 or 3
        r[#r + 1] = { genre = g, id = tonumber(id), rang = rang, nom = nom }
      end
      i = fin
    end
  end
  table.sort(r, function(a, b) if a.rang ~= b.rang then return a.rang < b.rang end if #a.nom ~= #b.nom then return #a.nom < #b.nom end if a.nom ~= b.nom then return a.nom < b.nom end if a.genre ~= b.genre then return a.genre < b.genre end return a.id < b.id end)
  for k = #r, (maxi or 200) + 1, -1 do r[k] = nil end
  return r
end

-- Quêtes ----------------------------------------------------------------------------------
local RACES = { Human = 1, Orc = 2, Dwarf = 4, NightElf = 8, Scourge = 16, Tauren = 32, Gnome = 64, Troll = 128 }
local bit = bit or bit32
local function moi()
  local _, race = UnitRace("player") local _, _, classe = UnitClass("player")
  return RACES[race] or UnitFactionGroup("player") == "Alliance" and 77 or 178, classe and 2 ^ (classe - 1) or 0, UnitFactionGroup("player")
end
local function faite(id) local v = C_QuestLog.IsQuestFlaggedCompleted(id) return connu(v) and v or false end
E.Faite = faite
local function encours(id) return C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id) or false end
function E.PourMoi(q)
  local race, classe = moi()
  return (q.races == 0 or bit.band(q.races, race) ~= 0) and (q.classes == 0 or bit.band(q.classes, classe) ~= 0)
end
-- Ce qui empêche encore de la prendre, ou rien.
function E.Bloque(q)
  if faite(q.id) then return "faite" end
  for _, x in ipairs(q.sauf) do if faite(x) then return "remplacee", x end end
  for _, x in ipairs(q.avantTous) do if not faite(x) then return "avant", x end end
  if #q.avant > 0 then
    local ok, reste = false, nil
    for _, x in ipairs(q.avant) do if faite(x) then ok = true elseif not reste then reste = x end end
    if not ok then return "avant", reste end
  end
  if UnitLevel("player") < q.mini then return "niveau", q.mini end
end
-- Fêtes et événements : leurs quêtes n'existent que quelques jours par an.
local FETES = { [-22] = true, [-284] = true, [-364] = true, [-365] = true, [-366] = true, [-368] = true, [-369] = true, [-370] = true, [-374] = true, [-375] = true, [-376] = true }
-- Quêtes à prendre dans la zone de cette carte : celles dont le donneur s'y trouve.
-- « souffle » : rend la main de temps en temps, car lire toutes les quêtes prend plus d'un dixième de seconde.
function E.AFaire(carte, souffle)
  local z = base and zonesDe(carte)
  local r = {}
  if not z then return r end
  local niveau, tag, de = UnitLevel("player"), "|", nil
  local zones, voit = "/" .. z .. ":", {}
  local function la(genre, id)
    local c = genre .. id
    if voit[c] == nil then
      local l = ligne(genre, id)
      local p = l and lieux(decoupe(l)[genre == "creature" and 8 or 2]) or {}
      voit[c] = false
      for _, x in ipairs(p) do local y = x.z while y do if y == z then voit[c] = true break end y = base.zones[y] and base.zones[y][1] == 0 and base.zones[y][3] or nil end end
    end
    return voit[c]
  end
  for _, bloc in ipairs(base.quete) do
    for id, l in bloc[2]:gmatch("\n(%d+)|([^\n]*)") do
      if souffle then souffle() end
      local niv, mini = l:match("^[^|]*|(%d+)|(%d+)|")
      niv, mini, id = tonumber(niv) or 0, tonumber(mini) or 0, tonumber(id)
      if mini <= niveau and niv > 0 and not faite(id) and not encours(id) then
        local q = LIT.quete(decoupe(l)) q.id, q.genre = id, "quete"
        if not q.repete and not FETES[q.zone] and E.PourMoi(q) and not E.Bloque(q) then
          for _, g in ipairs({ "creature", "chose" }) do for _, x in ipairs(q.debut[g]) do if la(g, x) then r[#r + 1] = q break end end if r[#r] == q then break end end
        end
      end
    end
  end
  -- Une quête grise ne rapporte presque rien : elle passe après.
  local function gris(q) return niveau - q.niv > (niveau < 40 and 5 + math.floor(niveau / 10) or 1 + math.floor(niveau / 5)) end
  for _, q in ipairs(r) do q.gris = gris(q) end
  table.sort(r, function(a, b) if a.gris ~= b.gris then return b.gris end if a.condition ~= b.condition then return b.condition end if a.niv ~= b.niv then return a.niv < b.niv end return a.id < b.id end)
  return r
end

-- Recettes : d'où vient celle qui manque ---------------------------------------------------
-- Du même camp que le personnage, ou neutre.
local function amical(camp) local moi_ = UnitFactionGroup("player") == "Alliance" and "A" or "H" return camp == "" or camp:find(moi_, 1, true) ~= nil end
-- Le plus proche : sur la carte où se trouve le personnage d'abord, sinon le premier de la liste.
local function proche(l)
  local ici = C_Map.GetBestMapForUnit("player")
  for _, d in ipairs(l) do for _, x in ipairs(d.lieux) do local _, m = E.Zone(x.z) if connu(ici) and m and m == ici then return d end end end
  return l[1]
end
-- Rend les phrases à lire, la fiche à ouvrir et le rang demandé. Sans plan connu, la recette vient en général d'un maître.
function E.Recette(sort, metier)
  if not base or not base.recettes then return nil end
  local plans, rang = base.recettes:match("\n" .. sort .. "|([%d,]*)|(%d*)")
  local l = {}
  if not plans then
    local m = {}
    for _, id in ipairs(nombres(base.maitres[metier])) do local d = E.Fiche("creature", id) if d and amical(d.camp) and #d.lieux > 0 then m[#m + 1] = d end end
    local d = proche(m)
    l[1] = "Aucun plan connu : elle s'apprend en général chez un maître du métier."
    if d then l[2] = "Le plus proche : " .. d.nom .. (E.Zone(d.lieux[1].z) and ", " .. E.Zone(d.lieux[1].z) or "") .. "." end
    return l, d and { "creature", d.id }, nil
  end
  local premier
  for _, id in ipairs(nombres(plans)) do
    local d = E.Fiche("objet", id)
    if d then
      premier = premier or id
      if #l < 6 then
        l[#l + 1] = "|cffe9bd77" .. d.nom .. "|r"
        local v = {} for _, x in ipairs(d.vendeurs) do local c = E.Fiche("creature", x) if c and amical(c.camp) then v[#v + 1] = c end end
        for k = 1, math.min(3, #v) do local z = v[k].lieux[1] and E.Zone(v[k].lieux[1].z) l[#l + 1] = "Vendu par " .. v[k].nom .. (z and ", " .. z or "") end
        if #v > 3 then l[#l + 1] = "et " .. #v - 3 .. (#v > 4 and " autres vendeurs" or " autre vendeur") end
        if #d.gain > 0 then local q = E.Fiche("quete", d.gain[1]) if q then l[#l + 1] = "Récompense de « " .. q.nom .. " »" end end
        if #d.depouille > 0 then local c = E.Fiche("creature", d.depouille[1]) l[#l + 1] = #d.depouille > 3 and "Butin de nombreuses créatures" or c and "Butin de " .. c.nom or nil end
        if #d.dans > 0 or #d.sacs > 0 then l[#l + 1] = "Dans des coffres ou des conteneurs" end
        if #v == 0 and #d.gain == 0 and #d.depouille == 0 and #d.dans == 0 and #d.sacs == 0 then l[#l + 1] = "Provenance inconnue" end
      end
    end
  end
  if not premier then return nil end
  return l, { "objet", premier }, tonumber(rang)
end
local rangs
function E.RangRecette(sort)
  if not base or not base.recettes then return nil end
  if not rangs then rangs = {} for i, r in base.recettes:gmatch("\n(%d+)|[%d,]*|(%d*)") do rangs[tonumber(i)] = tonumber(r) end end
  return rangs[tonumber(sort)]
end

-- Infobulles : l'utilité d'un objet pour les quêtes de ce personnage ------------------------
local usage = {}
function E.Usage(id)
  local u = usage[id]
  if u then return u end
  u = {}
  local l = ligne("objet", id)
  if l then
    local f = decoupe(l)
    local s = tonumber(f[13])
    if s and not faite(s) then local q = E.Fiche("quete", s) if q and E.PourMoi(q) then u[#u + 1] = "Commence : " .. q.nom .. " (" .. q.niv .. ")" end end
    local n = 0
    for _, x in ipairs(nombres(f[12])) do
      if not faite(x) then local q = E.Fiche("quete", x) if q and E.PourMoi(q) then n = n + 1 if n <= 3 then u[#u + 1] = (encours(x) and "Quête en cours : " or "Quête : ") .. q.nom .. " (" .. q.niv .. ")" end end end
    end
    if n > 3 then u[#u + 1] = "et " .. n - 3 .. (n > 4 and " autres quêtes" or " autre quête") end
  end
  usage[id] = u
  return u
end
B.modules[#B.modules + 1] = { "encyclopédie", function()
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED" }) do pcall(e.RegisterEvent, e, n) end
  e:SetScript("OnEvent", function() usage = {} end)
  if not B.db.encycloBulle then return end
  if TooltipDataProcessor and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(t, d)
      if not base or t ~= GameTooltip and t ~= ItemRefTooltip or not d or not connu(d.id) or not d.id or not B.db.encycloBulle then return end
      local ok, u = pcall(E.Usage, d.id)
      if ok then for _, s in ipairs(u) do t:AddLine(s, B.OR[1], B.OR[2], B.OR[3]) end end
    end)
  end
  -- Chargée au calme, une fois le monde affiché : la première infobulle n'attend pas.
  local function charge() if InCombatLockdown() then C_Timer.After(15, charge) return end E.Charge() end
  C_Timer.After(12, B.Garde("encyclopédie", charge))
end }

-- Fenêtre ------------------------------------------------------------------------------------
B.ModuleFenetre("fenêtre de l'encyclopédie", function()
  if B.Eteint("encyclopédie") then return end
  local G, f = B.GLACE, nil
  local mot, genre, choisie, passe = "", nil, nil, {}
  local ICONE = { objet = "backpack", creature = "paw-print", quete = "scroll-text", chose = "shapes" }
  local GENRE = { objet = "Objet", creature = "Personnage ou créature", quete = "Quête", chose = "Objet du monde" }
  local METAL = { "élite", "rare et élite", "boss", "rare" }
  local ouvre, fiche
  local function couleurNiveau(n)
    local d = n - UnitLevel("player")
    if d >= 5 then return 1, .45, .4 elseif d >= 3 then return 1, .65, .4 elseif d >= -2 then return 1, .88, .5 end
    local m = UnitLevel("player")
    if -d > (m < 40 and 5 + math.floor(m / 10) or 1 + math.floor(m / 5)) then return .66, .72, .76 end
    return .55, .9, .6
  end
  local function niveaux(c) return c.haut == 0 and "" or c.rang == 3 and "boss" or c.bas == c.haut and "niveau " .. c.haut or "niveau " .. c.bas .. " à " .. c.haut end
  local function premiereZone(c) local l = c.lieux[1] local n = l and E.Zone(l.z) return n and n .. (#c.lieux > 1 and " +" .. #c.lieux - 1 or "") or "" end
  -- Ligne qui mène à une autre fiche.
  local function lien(g, id)
    local d = E.Fiche(g, id)
    if not d then return end
    local x = { genre = g, id = id, t = d.nom }
    if g == "objet" then x.c = { B.Qualite(d.q) } x.d = d.niv and d.niv > 1 and "niveau " .. d.niv or ""
    elseif g == "creature" then x.d = premiereZone(d) x.s = niveaux(d)
    elseif g == "quete" then x.c = { couleurNiveau(d.niv) } x.d = "niveau " .. d.niv x.fait = E.Faite(id) x.autre = not E.PourMoi(d)
    else x.d = premiereZone(d) end
    return x
  end
  local function section(l, titre, g, ids)
    if not ids or #ids == 0 then return end
    local s = {} for _, id in ipairs(ids) do local x = lien(g, id) if x then s[#s + 1] = x end end
    if #s == 0 then return end
    l[#l + 1] = { titre = titre, n = #s }
    for _, x in ipairs(s) do l[#l + 1] = x end
  end
  local function bouts(l, titre, t) local n = #l section(l, titre, "creature", t.creature) section(l, #l > n and "ou" or titre, "chose", t.chose) section(l, #l > n and "ou" or titre, "objet", t.objet) end
  local function ouEst(l, d)
    local n = 0
    for _, x in ipairs(d.lieux) do
      local nom, carte = E.Zone(x.z)
      if nom then
        if n == 0 then l[#l + 1] = { titre = "Où" } end
        n = n + 1
        l[#l + 1] = { t = nom, icone = "epingle", d = #x.p > 0 and (#x.p == 1 and ("%.0f, %.0f"):format(x.p[1][1], x.p[1][2]) or #x.p .. " endroits") or "à l'intérieur", va = #x.p > 0 and carte and { carte, x.p, d.nom } or nil }
      end
    end
  end
  -- Le point le plus proche si le personnage est déjà sur cette carte, sinon le premier.
  local function vers(v)
    local carte, p, nom = v[1], v[2], v[3]
    local c, best = p[1], nil
    local ici = C_Map.GetBestMapForUnit("player")
    local m = connu(ici) and ici == carte and C_Map.GetPlayerMapPosition(carte, "player")
    if m then
      local x, y = m:GetXY()
      if connu(x) and x then for _, q in ipairs(p) do local d = ((q[1] / 100 - x) * 1.5) ^ 2 + (q[2] / 100 - y) ^ 2 if not best or d < best then best, c = d, q end end end
    end
    if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(carte) then B.Avis("Cette carte n'accepte pas de repère") return end
    B.VaVers(carte, c[1] / 100, c[2] / 100, nom)
    PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
    f.temoin:Hide()
    if B.CarteLieu then B.CarteLieu(carte, c[1] / 100, c[2] / 100) end
    B.Avis("Repère posé : " .. nom)
  end
  local ARMES = { [2] = "Arme", [4] = "Armure", [0] = "Consommable", [1] = "Sac", [5] = "Composant", [6] = "Munition", [7] = "Artisanat", [9] = "Recette", [11] = "Carquois", [12] = "Quête", [13] = "Clé", [15] = "Divers" }
  local function contenu(d)
    local l, sous, texte = {}, "", ""
    if d.genre == "objet" then
      local c = tonumber(d.classe:match("^%d+"))
      sous = (ARMES[c] or "Objet") .. (d.ilvl > 1 and (c == 2 or c == 4) and ", niveau d'objet " .. d.ilvl or "") .. (d.niv > 1 and ", requis " .. d.niv or "") .. (d.prix > 0 and "     " .. B.Argent(d.prix) or "")
      if d.commence then section(l, "Commence la quête", "quete", { d.commence }) end
      section(l, "Sert à", "quete", d.sert) section(l, "Récompense de", "quete", d.gain)
      section(l, "Vendu par", "creature", d.vendeurs) section(l, "Se trouve sur", "creature", d.depouille) section(l, "Se trouve dans", "chose", d.dans) section(l, "Contenu dans", "objet", d.sacs)
      if #l == 0 then texte = d.classe == "7.5" and "Butin courant des humanoïdes." or "Provenance inconnue : fabrication, butin commun à de nombreuses créatures, ou objet absent du jeu." end
    elseif d.genre == "creature" then
      sous = (d.titre ~= "" and d.titre .. ", " or "") .. niveaux(d) .. (d.rang > 0 and d.rang ~= 3 and ", " .. (METAL[d.rang] or "") or "") .. (d.camp == "A" and ", Alliance" or d.camp == "H" and ", Horde" or "")
      ouEst(l, d) section(l, "Donne", "quete", d.debute) section(l, "Termine", "quete", d.finit) section(l, "Vend", "objet", d.vend) section(l, "Butin", "objet", d.donne)
    elseif d.genre == "chose" then
      sous = GENRE.chose ouEst(l, d) section(l, "Donne", "quete", d.debute) section(l, "Termine", "quete", d.finit) section(l, "Contient", "objet", d.contient)
    else
      local z = d.zone > 0 and E.Zone(d.zone)
      sous = "Niveau " .. d.niv .. (d.mini > 1 and ", dès le niveau " .. d.mini or "") .. (z and ", " .. z or "") .. (d.repete and ", répétable" or "")
      local quoi, x = E.Bloque(d)
      local etat = not E.PourMoi(d) and "Réservée à d'autres races ou classes." or C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(d.id) and "|cffe9bd77En cours.|r" or quoi == "faite" and "|cff8edc9aDéjà faite.|r" or quoi == "avant" and "|cffe9bd77D'abord : " .. (E.Nom("quete", x) or "une autre quête") .. ".|r" or quoi == "niveau" and "|cffe9bd77À partir du niveau " .. x .. ".|r" or quoi == "remplacee" and "Exclue par une quête déjà faite." or d.condition and "|cffe9bd77Demande un métier ou une réputation.|r" or "|cff8edc9aÀ prendre.|r"
      texte = etat .. (d.texte ~= "" and "\n" .. d.texte or "")
      bouts(l, "Se prend auprès de", d.debut) section(l, "À tuer ou à voir", "creature", d.tuer) section(l, "À utiliser", "chose", d.toucher) section(l, "À rapporter", "objet", d.porter) bouts(l, "Se rend auprès de", d.fin)
      section(l, "Récompenses", "objet", d.gains)
      local avant = {} for _, v in ipairs(d.avantTous) do avant[#avant + 1] = v end for _, v in ipairs(d.avant) do avant[#avant + 1] = v end
      section(l, "Avant", "quete", avant) if d.apres then section(l, "Après", "quete", { d.apres }) end
    end
    return l, sous, texte
  end
  local function montre(neuf)
    local d = choisie and E.Fiche(choisie.genre, choisie.id)
    f.fiche:SetShown(d ~= nil) f.vide:SetShown(d == nil and E.Prete())
    f.retour:SetShown(#passe > 0)
    if not d then return end
    local l, sous, texte = contenu(d)
    f.nom:SetText(d.nom) if d.genre == "objet" then f.nom:SetTextColor(B.Qualite(d.q)) else f.nom:SetTextColor(1, 1, 1) end
    f.detail_:SetText(sous) f.dit:SetText(texte)
    local y = 74 + (texte ~= "" and (f.dit:GetStringHeight() or 20) + 14 or 0)
    f.liens:ClearAllPoints() f.liens:SetPoint("TOPLEFT", 0, -y) f.liens:SetHeight(math.max(80, 520 - y))
    f.liens.Donne(l, neuf)
  end
  -- Quêtes à prendre ici : lues quelques millisecondes par image, la liste arrive juste après la fenêtre.
  local travail, porteur = nil, CreateFrame("Frame")
  porteur:Hide()
  porteur:SetScript("OnUpdate", B.Garde("encyclopédie", function()
    local debut, co = debugprofilestop and debugprofilestop() or 0, travail
    if not co or not f.temoin:IsShown() then travail = nil porteur:Hide() return end
    repeat
      local ok, e = coroutine.resume(co)
      if not ok then travail = nil porteur:Hide() error(e, 0) end
    until coroutine.status(co) == "dead" or debugprofilestop and debugprofilestop() - debut > 4
    if coroutine.status(co) == "dead" and travail == co then travail = nil porteur:Hide() end
  end))
  local function aPrendre(carte, neuf)
    if neuf then f.liste.Donne({}, true) end
    travail = coroutine.create(function()
      local k = 0
      local l = {}
      for _, q in ipairs(E.AFaire(carte, function() k = k + 1 if k % 40 == 0 then coroutine.yield() end end)) do local v = lien("quete", q.id) if v then v.d = q.niv .. (q.condition and " *" or "") l[#l + 1] = v end end
      f.rien:SetShown(#l == 0)
      f.liste.Donne(l, neuf)
    end)
    porteur:Show()
  end
  local function resultats(neuf)
    travail = nil
    local ok, pourquoi = E.Charge()
    if not ok then f.titreListe:SetText("") f.rien:SetText(InCombatLockdown() and "L'encyclopédie se charge hors combat." or pourquoi == "DISABLED" and "L'addon « BigiUI - encyclopédie » est désactivé dans la liste des addons." or "L'addon « BigiUI - encyclopédie » n'est pas installé.") f.rien:Show() f.liste.Donne({}, neuf) return end
    local l = {}
    if #mot >= 2 then
      for _, x in ipairs(E.Cherche(mot, genre, 200)) do local v = lien(x.genre, x.id) if v then l[#l + 1] = v end end
      f.titreListe:SetText(#l == 0 and "" or #l == 200 and "Les 200 premiers résultats" or #l .. (#l > 1 and " résultats" or " résultat"))
      f.rien:SetText("Aucun résultat.")
    else
      local carte = C_Map.GetBestMapForUnit("player")
      local info = connu(carte) and carte and C_Map.GetMapInfo(carte)
      f.titreListe:SetText("Quêtes à prendre" .. (info and info.name and " : " .. info.name or ""))
      f.rien:SetText("Aucune quête à prendre ici.")
      if connu(carte) and carte then f.rien:Hide() aPrendre(carte, neuf) return end
    end
    f.rien:SetShown(#l == 0)
    f.liste.Donne(l, neuf)
    if not choisie and l[1] and #mot >= 2 then choisie = { genre = l[1].genre, id = l[1].id } f.liste.Donne(l) end
  end
  function ouvre(g, id, muet)
    if choisie and not muet and (choisie.genre ~= g or choisie.id ~= id) then passe[#passe + 1] = choisie if #passe > 40 then table.remove(passe, 1) end end
    choisie = { genre = g, id = id }
    PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
    f.liste.Donne(f.liste.donnees) montre(true)
  end
  f = B.Fen({ cle = "encyclopedie", titre = "Encyclopédie", l = 1010, h = 640, y = 20, maj = B.Garde("encyclopédie", function(_, neuf) resultats(neuf) montre(neuf) end), evs = { "ZONE_CHANGED_NEW_AREA", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "PLAYER_REGEN_ENABLED" } })
  local dos = CreateFrame("Frame", nil, f) dos:SetPoint("TOPLEFT", -34, 26) dos:SetPoint("BOTTOMRIGHT", 34, -30) dos:SetFrameLevel(math.max(1, f:GetFrameLevel() - 1)) dos:EnableMouse(true)
  local om = dos:CreateTexture(nil, "BACKGROUND", nil, -8) om:SetTexture(B.IMG .. "nuit") om:SetPoint("TOPLEFT", -60, 46) om:SetPoint("BOTTOMRIGHT", 60, -70) om:SetVertexColor(0, 0, 0, .8)
  B.Carte(dos, 14, .03, .045, .062, .96) B.Bord(dos, 14, 1, 1, 1, .1)
  local lum = B.Lumiere(dos, "lueur", 700, 420, G, .16, "BACKGROUND", 3) lum:SetPoint("CENTER", dos, "TOPLEFT", 200, -20)
  local attente = 0
  local cherche = B.Recherche(f, 340, function(t)
    t = t:gsub("^%s+", "")
    -- Le jeu signale aussi le champ vide à sa première apparition : rien n'a changé, la fiche demandée reste.
    if t == mot then return end
    mot = t
    -- La liste suit la frappe, un court instant après la dernière lettre.
    attente = attente + 1 local la = attente
    C_Timer.After(.18, B.Garde("encyclopédie", function() if la == attente and f.temoin:IsShown() then choisie, passe = nil, {} resultats(true) montre(true) end end))
  end, "Objet, créature, quête…") cherche:SetPoint("TOPLEFT", 0, -62)
  local genres = B.Segments(f, { "Tout", "Objets", "Créatures", "Quêtes", "Monde" }, function(i) genre = ({ nil, "objet", "creature", "quete", "chose" })[i] if i == 1 then genre = nil end resultats(true) montre(true) end, 15, 16) genres:SetPoint("TOPLEFT", 0, -100) genres.Va(1, true)
  f.titreListe = B.Texte(f, 14, "LEFT") f.titreListe:SetPoint("TOPLEFT", 2, -140) f.titreListe:SetSize(340, 18) f.titreListe:SetWordWrap(false) f.titreListe:SetTextColor(.7, .78, .83)
  local function rangee(large)
    return function(r)
      r.g = B.Lumiere(r, "fuite", large, 32, G, .26, "BACKGROUND") r.g:SetPoint("LEFT") r.g:SetAlpha(0)
      r.i = B.Image(r, "backpack", 16) r.i:SetPoint("LEFT", 6, 0)
      r.t = B.Texte(r, 16, "LEFT") r.t:SetPoint("LEFT", 30, 0) r.t:SetHeight(20) r.t:SetWordWrap(false)
      r.d = B.Texte(r, 14, "RIGHT") r.d:SetPoint("RIGHT", -8, 0) r.d:SetHeight(18) r.d:SetWordWrap(false) r.d:SetTextColor(.66, .74, .8)
      r.h_ = B.Texte(r, 15, "LEFT", "SemiBold") r.h_:SetPoint("BOTTOMLEFT", 2, 5) r.h_:SetTextColor(G[1], G[2], G[3])
      local function lueur(_, v) r.g:SetAlpha(math.max(r.la and .32 or 0, .2 * v)) end
      r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
      r:SetScript("OnEnter", function()
        local d = r.donnee if not d or d.titre then return end
        B.Anime(r, "m_l", 1, 16, lueur)
        if d.genre == "objet" then GameTooltip:SetOwner(r, "ANCHOR_RIGHT") GameTooltip:SetHyperlink("item:" .. d.id) GameTooltip:Show()
        elseif d.va then GameTooltip:SetOwner(r, "ANCHOR_RIGHT") GameTooltip:SetText("Poser un repère", 1, 1, 1) GameTooltip:AddLine("Le feu follet y conduit.", .8, .86, .9) GameTooltip:Show() end
      end)
      r:SetScript("OnLeave", function() B.Anime(r, "m_l", 0, 9, lueur) GameTooltip:Hide() end)
      r:SetScript("OnClick", function(_, b)
        local d = r.donnee if not d or d.titre then return end
        if d.va then vers(d.va) return end
        if not d.genre then return end
        if b == "RightButton" then if #passe > 0 then f.retour:Click() end return end
        if d.genre == "objet" and IsModifiedClick() then local _, l = C_Item.GetItemInfo(d.id) if l and HandleModifiedItemClick(l) then return end end
        ouvre(d.genre, d.id)
      end)
      r.Lueur = lueur
    end
  end
  local function remplit(large, gauche)
    return function(r, d)
      r.h_:SetText(d.titre and d.titre .. (d.n and d.n > 1 and "   |cff8fa3ae" .. d.n .. "|r" or "") or "")
      r.i:SetShown(not d.titre) r.t:SetShown(not d.titre) r.d:SetShown(not d.titre)
      r.la = gauche and choisie and d.genre == choisie.genre and d.id == choisie.id or false r.Lueur(nil, 0)
      if d.titre then r.opacite = 1 return end
      r.i:SetTexture(B.IMG .. (d.fait and "check" or d.icone or ICONE[d.genre])) if d.fait then r.i:SetVertexColor(.55, .86, .6) else r.i:SetVertexColor(.6, .7, .76) end
      local droite = (gauche and d.genre ~= "quete" and d.genre ~= "objet" and "" or d.s and d.s ~= "" and d.s .. "   " or "") .. (d.d or "")
      r.d:SetText(droite)
      r.t:SetWidth(math.max(60, large - 52 - math.min(large * .55, r.d:GetStringWidth() or 0))) r.t:SetText(d.t)
      local c = d.c or { .93, .96, .98 } r.t:SetTextColor(c[1], c[2], c[3]) r.opacite = (d.fait or d.autre) and .6 or 1
    end
  end
  f.liste = B.Liste(f, 350, 450, 32, rangee(330), remplit(340, true)) f.liste:SetPoint("TOPLEFT", 0, -166)
  f.rien = B.Texte(f, 16, "LEFT") f.rien:SetPoint("TOPLEFT", 2, -172) f.rien:SetWidth(330) f.rien:SetTextColor(.78, .85, .89)
  f.fiche = CreateFrame("Frame", nil, f) f.fiche:SetSize(610, 580) f.fiche:SetPoint("TOPLEFT", 396, -56)
  f.nom = B.Texte(f.fiche, 28, "LEFT", "Light") f.nom:SetPoint("TOPLEFT") f.nom:SetSize(500, 34) f.nom:SetWordWrap(false)
  f.detail_ = B.Texte(f.fiche, 15, "LEFT") f.detail_:SetPoint("TOPLEFT", 1, -38) f.detail_:SetSize(596, 20) f.detail_:SetWordWrap(false) f.detail_:SetTextColor(.7, .78, .83)
  f.dit = B.Texte(f.fiche, 16, "LEFT") f.dit:SetPoint("TOPLEFT", 1, -70) f.dit:SetWidth(590) f.dit:SetSpacing(4) f.dit:SetTextColor(.86, .91, .94)
  f.liens = B.Liste(f.fiche, 610, 500, 30, rangee(560), remplit(600, false))
  f.retour = B.Bouton(f, 96, 30, "Retour", function() local x = table.remove(passe) if x then ouvre(x.genre, x.id, true) end end) f.retour:SetPoint("TOPRIGHT", -44, -8)
  f.vide = B.Texte(f, 17, "LEFT") f.vide:SetPoint("TOPLEFT", 398, -172) f.vide:SetWidth(560) f.vide:SetSpacing(6) f.vide:SetTextColor(.78, .85, .89)
  f.vide:SetText("Tapez un nom, même incomplet, sans accent s'il le faut.\nD'où vient un objet, à quelle quête il sert, où se tient un personnage, ce que donne une créature.\n\nÀ gauche : les quêtes que ce personnage peut prendre ici.")
  function B.PageEncyclopedie(g, id)
    if g then passe = {} choisie = { genre = g, id = id } end
    if f.temoin:IsShown() then if g then f.Rafraichit() montre(true) else f.temoin:Hide() end else f.temoin:Show() end
  end
  -- Alt + clic sur un objet des sacs, du marchand ou de l'équipement : sa fiche.
  if hooksecurefunc and HandleModifiedItemClick then hooksecurefunc("HandleModifiedItemClick", function(l)
    if IsAltKeyDown() and not IsShiftKeyDown() and not IsControlKeyDown() and type(l) == "string" then local id = tonumber(l:match("item:(%d+)")) if id and E.Charge() then B.PageEncyclopedie("objet", id) end end
  end) end
end)
