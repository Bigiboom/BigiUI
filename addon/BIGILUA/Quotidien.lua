local _, B = ...
-- Le quotidien : expérience par heure, nourriture et soins, butin rapide, sacs presque pleins, tous les personnages.
local connu = B.Connu
local function ecoute(l, nom, f)
  local e = CreateFrame("Frame")
  for _, n in ipairs(l) do pcall(e.RegisterEvent, e, n) end
  e:SetScript("OnEvent", B.Garde(nom, f))
  return e
end
local function duree(s) return B.Donjons.Duree(s) end

-- Consommables ----------------------------------------------------------------------------
-- Ce que rend un objet se lit dans son infobulle : « Rend 1050 à 1750 points de vie ».
local rendu = {}
local function lisRendu(id)
  if rendu[id] then return rendu[id] end
  local ok, d = pcall(C_TooltipInfo and C_TooltipInfo.GetItemByID or error, id)
  if not ok or not d or type(d.lines) ~= "table" then return nil end
  local r, n = { vie = 0, mana = 0 }, 0
  for _, l in ipairs(d.lines) do
    local s = l.leftText
    if connu(s) and type(s) == "string" then
      n = n + 1
      s = s:gsub("\194\160", " "):gsub("\226\128\175", " "):gsub("(%d) (%d%d%d)", "%1%2"):gsub("(%d)[.,](%d%d%d)", "%1%2"):lower()
      for v in s:gmatch("(%d+) points? de vie") do r.vie = math.max(r.vie, tonumber(v)) end
      for v in s:gmatch("(%d+) points? de mana") do r.mana = math.max(r.mana, tonumber(v)) end
      for v in s:gmatch("(%d+) health") do r.vie = math.max(r.vie, tonumber(v)) end
      for v in s:gmatch("(%d+) mana") do r.mana = math.max(r.mana, tonumber(v)) end
      if (s .. " "):find("nourri[^t]") or s:find("well fed", 1, true) then r.festin = true end
    end
  end
  -- Infobulle pas encore reçue : relue au prochain passage.
  if n < 2 then return nil end
  rendu[id] = r
  return r
end
local REPAS, POTION, PIERRE = 5, 1, 8
-- quoi : « vie » ou « mana ». potion : true pour les potions, « pierre » pour les pierres de soins, rien pour la nourriture et les boissons.
-- À valeur proche, ce qui ne coûte rien passe d'abord ; un plat qui donne un bonus passe en dernier.
function B.Consommable(quoi, potion)
  local mieux, note, nombre
  local niveau = UnitLevel("player")
  for sac = 0, 4 do
    for i = 1, C_Container.GetContainerNumSlots(sac) or 0 do
      local x = C_Container.GetContainerItemInfo(sac, i)
      local id = x and x.itemID
      if connu(id) and id then
        local _, _, _, _, _, classe, sous = C_Item.GetItemInfoInstant(id)
        local bon = classe == 0 and sous == (potion == "pierre" and PIERRE or potion and POTION or REPAS)
        if bon then
          local r, _, _, _, _, requis = lisRendu(id), C_Item.GetItemInfo(id)
          if r and r[quoi] > 0 and (requis or 0) <= niveau then
            local n = r[quoi] * (r.festin and .3 or 1) * (x.hasNoValue and 1.15 or 1)
            if not note or n > note then mieux, note, nombre = id, n, C_Item.GetItemCount(id) end
          end
        end
      end
    end
  end
  return mieux, nombre
end

-- Une touche pour les soins d'urgence : pierre de soins, puis potion. Une seule action par appui.
B.modules[#B.modules + 1] = { "soins d'urgence", function()
  local b = CreateFrame("Button", "BIGILUASoinsTouche", UIParent, "SecureActionButtonTemplate")
  b:RegisterForClicks("AnyUp", "AnyDown") b:SetAttribute("useOnKeyDown", false) b:SetAttribute("type", "macro")
  local sale, attend = true, false
  local function maj()
    if InCombatLockdown() then sale = true return end
    sale = false
    ClearOverrideBindings(b)
    local k = B.db.soinsTouche
    if not k or k == "" then return end
    local pierre, potion = B.Consommable("vie", "pierre"), B.Consommable("vie", true)
    local l = {}
    -- La séquence n'avance qu'après un usage réussi : une pierre encore en recharge barrerait la potion.
    local reste = 0
    if pierre then
      local debut, long = C_Item.GetItemCooldown(pierre)
      if connu(debut) and connu(long) and debut and debut > 0 then reste = debut + long - GetTime() end
      if reste > 0 then
        if potion then pierre = nil end
        if not attend then attend = true C_Timer.After(reste + .5, B.Garde("soins d'urgence", function() attend = false B.SoinsMaj() end)) end
      end
    end
    if pierre and pierre ~= potion then l[1] = "item:" .. pierre end
    if potion then l[#l + 1] = "item:" .. potion end
    b.macro_ = #l == 2 and "/castsequence reset=combat " .. l[1] .. ", " .. l[2] or l[1] and "/use " .. l[1] or ""
    b:SetAttribute("macrotext", b.macro_)
    -- Rien dans les sacs : la touche garde son rôle habituel.
    if #l > 0 then SetOverrideBindingClick(b, true, k, "BIGILUASoinsTouche") end
  end
  B.SoinsMaj = maj
  local prevu
  ecoute({ "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "PLAYER_REGEN_ENABLED", "PLAYER_LEVEL_UP" }, "soins d'urgence", function(_, n)
    if n == "PLAYER_REGEN_ENABLED" and not sale or prevu or B.db.soinsTouche == "" then return end
    prevu = true
    C_Timer.After(1, B.Garde("soins d'urgence", function() prevu = false maj() end))
  end)
end }

-- Séance ------------------------------------------------------------------------------------
-- Expérience de la dernière heure, tenue d'un rechargement à l'autre.
local gains, debut = {}, nil
function B.Seance()
  if not debut then return nil end
  local t = time()
  while gains[1] and t - gains[1][1] > 3600 do table.remove(gains, 1) end
  local passe, xp = math.min(3600, t - debut), 0
  for _, g in ipairs(gains) do xp = xp + g[2] end
  if xp == 0 or passe < 300 then return nil end
  local parHeure = xp / passe * 3600
  return parHeure, (UnitXPMax("player") - UnitXP("player")) / parHeure * 3600
end
function B.SeanceTexte()
  local h, reste = B.Seance()
  if not h then return nil end
  return ("%s XP/h, niveau %d dans %s"):format(BreakUpLargeNumbers(math.floor(h + .5)), UnitLevel("player") + 1, duree(reste))
end
B.modules[#B.modules + 1] = { "séance", function()
  local d, cle = BIGILUA_DB, B.CleProfil()
  local s = type(d.seance) == "table" and d.seance or {}
  if s.qui == cle and type(s.vu) == "number" and type(s.debut) == "number" and type(s.gains) == "table" and time() - s.vu < 900 and time() >= s.vu then
    debut = s.debut
    for _, g in ipairs(s.gains) do if type(g) == "table" and type(g[1]) == "number" and type(g[2]) == "number" then gains[#gains + 1] = g end end
  else debut = time() end
  d.seance = { qui = cle, debut = debut, vu = time(), gains = gains }
  local xp, max = UnitXP("player"), UnitXPMax("player")
  ecoute({ "PLAYER_XP_UPDATE", "PLAYER_LOGOUT" }, "séance", function(_, n)
    d.seance.vu = time()
    if n ~= "PLAYER_XP_UPDATE" then return end
    local x, m = UnitXP("player"), UnitXPMax("player")
    if not connu(x) or not connu(m) then return end
    local v = x - xp
    if m ~= max or v < 0 then v = max - xp + x end
    xp, max = x, m
    if v > 0 then gains[#gains + 1] = { time(), v } end
  end)
end }

-- Butin ---------------------------------------------------------------------------------------
-- Le jeu ramasse objet par objet. Tout est pris d'un coup, avec les mêmes règles : la touche qui inverse le ramassage automatique compte toujours.
B.modules[#B.modules + 1] = { "butin rapide", function()
  local dernier = 0
  ecoute({ "LOOT_READY" }, "butin rapide", function(_, _, auto)
    if not B.db.butinRapide or GetTime() - dernier < .3 then return end
    if not connu(auto) then auto = C_CVar.GetCVarBool("autoLootDefault") ~= IsModifiedClick("AUTOLOOTTOGGLE") end
    if not auto then return end
    -- Maître du butin : le partage reste au joueur.
    local m = IsInGroup() and (C_PartyInfo and C_PartyInfo.GetLootMethod or GetLootMethod)
    m = m and m()
    if m == "master" or m == 2 then return end
    dernier = GetTime()
    for i = GetNumLootItems(), 1, -1 do
      local _, _, _, _, _, bloque = GetLootSlotInfo(i)
      if not bloque then LootSlot(i) end
    end
  end)
end }

-- Sacs ------------------------------------------------------------------------------------------
-- La pile qui rapporte le moins : objets gris d'abord, puis blancs. Jamais un objet de quête, ni rien de supérieur.
function B.MoinsCher()
  local mieux
  for sac = 0, 4 do
    for i = 1, C_Container.GetContainerNumSlots(sac) or 0 do
      local x = C_Container.GetContainerItemInfo(sac, i)
      if x and connu(x.itemID) and x.itemID and (x.quality or 9) <= 1 and not x.hasNoValue then
        local nom, _, _, _, _, _, _, _, _, _, prix, classe = C_Item.GetItemInfo(x.itemID)
        if nom and prix and prix > 0 and classe ~= 12 and classe ~= 6 then
          local v = prix * (x.stackCount or 1)
          local rang = (x.quality or 0) * 1e9 + v
          if not mieux or rang < mieux.rang then mieux = { rang = rang, valeur = v, nom = nom, nb = x.stackCount or 1 } end
        end
      end
    end
  end
  return mieux
end
B.modules[#B.modules + 1] = { "sacs pleins", function()
  local avant
  ecoute({ "BAG_UPDATE_DELAYED" }, "sacs pleins", function()
    local l = 0
    for i = 0, 4 do local n, famille = C_Container.GetContainerNumFreeSlots(i) if (famille or 0) == 0 then l = l + (n or 0) end end
    local seuil = B.db.sacsSeuil
    if avant and l < avant and l <= seuil and (avant > seuil or l == 0) and B.Avis and not (MerchantFrame and MerchantFrame:IsShown()) then
      local m = B.MoinsCher()
      B.Avis((l == 0 and "Sacs pleins" or l == 1 and "Une seule place dans les sacs" or l .. " places dans les sacs") .. (m and ". Le moins cher : " .. m.nom .. (m.nb > 1 and " x" .. m.nb or "") .. ", " .. B.Argent(m.valeur) or ""))
    end
    avant = l
  end)
end }

-- Personnages -------------------------------------------------------------------------------------
-- Chaque personnage est relevé pendant qu'il est joué. Le repos gagné depuis est estimé : 5 % d'un niveau toutes les huit heures à l'auberge, quatre fois moins ailleurs.
local function persos()
  if type(BIGILUA_DB.persos) ~= "table" then BIGILUA_DB.persos = {} end
  return BIGILUA_DB.persos
end
function B.Repos(p)
  if p.max then return nil end
  return math.min(1.5, (p.repos or 0) + math.max(0, time() - p.t) / 28800 * .05 * (p.auberge and 1 or .25))
end
B.modules[#B.modules + 1] = { "personnages", function()
  local function releve()
    local _, classe = UnitClass("player")
    local niv, max, xp = UnitLevel("player"), UnitXPMax("player"), UnitXP("player")
    if not connu(niv) or niv < 1 or not connu(max) or not connu(xp) then return end
    local repos = GetXPExhaustion and GetXPExhaustion()
    local libres, total = 0, 0
    for i = 0, 4 do local n, famille = C_Container.GetContainerNumFreeSlots(i) if (famille or 0) == 0 then libres, total = libres + (n or 0), total + (C_Container.GetContainerNumSlots(i) or 0) end end
    persos()[B.CleProfil()] = { nom = B.NomComplet(), classe = classe, niv = niv, max = niv >= GetMaxLevelForPlayerExpansion() or nil, pct = max > 0 and xp / max or 0, repos = connu(repos) and repos and max > 0 and repos / max or 0,
      or_ = GetMoney(), auberge = IsResting() or nil, zone = GetRealZoneText and GetRealZoneText() or nil, libres = libres, total = total, t = time() }
  end
  local prevu
  ecoute({ "PLAYER_ENTERING_WORLD", "PLAYER_MONEY", "PLAYER_XP_UPDATE", "PLAYER_UPDATE_RESTING", "ZONE_CHANGED_NEW_AREA", "BAG_UPDATE_DELAYED", "PLAYER_LOGOUT" }, "personnages", function(_, n)
    if n == "PLAYER_LOGOUT" then releve() return end
    if prevu then return end
    prevu = true
    C_Timer.After(4, B.Garde("personnages", function() prevu = false releve() end))
  end)
  B.PersosReleve = releve
end }

B.ModuleFenetre("mes personnages", function()
  if B.Eteint("personnages") then return end
  local f
  local function maj(_, neuf)
    if B.PersosReleve then B.PersosReleve() end
    local l, somme, moi = {}, 0, B.CleProfil()
    for cle, p in pairs(persos()) do
      if type(p) == "table" and type(p.t) == "number" and type(p.niv) == "number" then l[#l + 1] = { cle = cle, p = p } somme = somme + (tonumber(p.or_) or 0) end
    end
    table.sort(l, function(a, b) if (a.cle == moi) ~= (b.cle == moi) then return a.cle == moi end if a.p.niv ~= b.p.niv then return a.p.niv > b.p.niv end return a.cle < b.cle end)
    f.liste_.Donne(l, neuf)
    f.somme:SetText(B.Argent(somme)) f.compte_:SetText(#l .. (#l > 1 and " personnages relevés" or " personnage relevé"))
    f.seul:SetShown(#l < 2)
  end
  f = B.Fen({ cle = "persos", titre = "Mes personnages", l = 860, h = 600, y = 20, maj = B.Garde("mes personnages", maj), evs = { "PLAYER_MONEY" } })
  local dos = CreateFrame("Frame", nil, f) dos:SetPoint("TOPLEFT", -34, 26) dos:SetPoint("BOTTOMRIGHT", 34, -30) dos:SetFrameLevel(math.max(1, f:GetFrameLevel() - 1)) dos:EnableMouse(true)
  local om = dos:CreateTexture(nil, "BACKGROUND", nil, -8) om:SetTexture(B.IMG .. "nuit") om:SetPoint("TOPLEFT", -60, 46) om:SetPoint("BOTTOMRIGHT", 60, -70) om:SetVertexColor(0, 0, 0, .8)
  B.Carte(dos, 14, .03, .045, .062, .96) B.Bord(dos, 14, 1, 1, 1, .1)
  local lum = B.Lumiere(dos, "lueur", 700, 420, B.GLACE, .16, "BACKGROUND", 3) lum:SetPoint("CENTER", dos, "TOPLEFT", 200, -20)
  f.somme = B.Texte(f, 24, "LEFT", "Light") f.somme:SetPoint("TOPLEFT", 0, -66)
  f.compte_ = B.Texte(f, 15, "RIGHT") f.compte_:SetPoint("TOPRIGHT", -8, -72) f.compte_:SetTextColor(.7, .78, .83)
  f.liste_ = B.Liste(f, 860, 470, 58, function(r)
    r.t = B.Texte(r, 19, "LEFT") r.t:SetPoint("TOPLEFT", 4, -6) r.t:SetSize(330, 24) r.t:SetWordWrap(false)
    r.q = B.Texte(r, 14, "LEFT") r.q:SetPoint("TOPLEFT", 4, -32) r.q:SetSize(330, 18) r.q:SetWordWrap(false) r.q:SetTextColor(.68, .76, .81)
    r.f = B.Texte(r, 17, "LEFT") r.f:SetPoint("TOPLEFT", 350, -7)
    r.m = B.Texte(r, 14, "LEFT") r.m:SetPoint("TOPLEFT", 350, -32) r.m:SetTextColor(.68, .76, .81)
    r.x = B.Texte(r, 17, "RIGHT") r.x:SetPoint("TOPRIGHT", -8, -7)
    r.o = B.Texte(r, 14, "RIGHT") r.o:SetPoint("TOPRIGHT", -8, -32)
  end, function(r, d)
    local p, k = d.p, RAID_CLASS_COLORS[d.p.classe or ""]
    r.t:SetText(p.nom or d.cle) if k then r.t:SetTextColor(.25 + k.r * .75, .25 + k.g * .75, .25 + k.b * .75) else r.t:SetTextColor(1, 1, 1) end
    local ici = d.cle == B.CleProfil()
    r.q:SetText((p.zone or "") .. (ici and "" or (p.zone and ", " or "") .. "vu il y a " .. duree(time() - p.t)))
    r.f:SetText("Niveau " .. p.niv .. (p.max and "" or ("  |cffa9b8c1%.0f %%|r"):format((p.pct or 0) * 100)))
    local repos = B.Repos(p)
    r.m:SetText(not repos and "Niveau maximum" or repos >= 1.5 and "Repos au plus haut" or ("Repos : %s%d %% d'un niveau"):format(ici and "" or "environ ", math.floor(repos * 100 + .5)))
    if repos and repos >= 1.5 then r.m:SetTextColor(B.OR[1], B.OR[2], B.OR[3]) else r.m:SetTextColor(.68, .76, .81) end
    r.x:SetText(B.Argent(p.or_ or 0))
    r.o:SetText(p.total and p.total > 0 and p.libres .. (p.libres > 1 and " places libres" or " place libre") or "") if (p.libres or 9) < 4 then r.o:SetTextColor(1, .55, .48) else r.o:SetTextColor(.68, .76, .81) end
  end) f.liste_:SetPoint("TOPLEFT", 0, -112)
  f.seul = B.Texte(f, 15, "LEFT") f.seul:SetPoint("BOTTOMLEFT", 4, 8) f.seul:SetTextColor(.74, .81, .85) f.seul:SetText("Les autres s'ajoutent à leur prochaine connexion.")
  function B.PagePersos() f.temoin:SetShown(not f.temoin:IsShown()) end
end)
