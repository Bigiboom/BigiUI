local _, B = ...
-- Personnage : modèle 3D, équipement avec nom des emplacements, caractéristiques.
-- Au survol, un trait relie l'emplacement à la partie du corps concernée.
local EMPLACEMENTS = { "Armure",
  { "HeadSlot", "Tête", .5, .1 }, { "NeckSlot", "Cou", .5, .19 }, { "ShoulderSlot", "Épaules", .64, .22 }, { "BackSlot", "Dos", .6, .36 }, { "ChestSlot", "Torse", .5, .32 },
  { "WristSlot", "Poignets", .69, .44 }, { "HandsSlot", "Mains", .71, .5 }, { "WaistSlot", "Taille", .5, .47 }, { "LegsSlot", "Jambes", .55, .66 }, { "FeetSlot", "Pieds", .56, .9 }, "Bijoux",
  { "Finger0Slot", "Anneau", .71, .52 }, { "Finger1Slot", "Anneau", .29, .52 }, { "Trinket0Slot", "Bijou", .5, .4 }, { "Trinket1Slot", "Bijou", .5, .4 }, "Armes",
  { "MainHandSlot", "Main droite", .29, .5 }, { "SecondaryHandSlot", "Main gauche", .71, .5 }, { "RangedSlot", "À distance", .4, .4 }, { "AmmoSlot", "Munitions", .4, .4 }, "Tenue",
  { "ShirtSlot", "Chemise", .5, .3 }, { "TabardSlot", "Tabard", .5, .38 },
}
local HONNEUR = 2800
local HL, PAS = 36, 40
local f, objets, brouillon, fil = nil, {}, nil, nil

-- Trait de liaison, terminé par un point.
local function relie(b)
  if not B.db.anims then return end
  local z = f.heros
  fil.b = b
  B.Tween(fil, "m_v", 0, 1, .32, function(_, v)
    local x1, y1 = z.x + z:GetWidth() * b.cx, z.y - z:GetHeight() * b.cy
    local x0, y0 = b.px + 4, b.py - HL / 2
    local x, y = x0 + (x1 - x0) * v, y0 + (y1 - y0) * v
    for _, l in ipairs(fil.l) do l:SetStartPoint("TOPLEFT", f, x0, y0) l:SetEndPoint("TOPLEFT", f, x, y) end
    fil.p:SetPoint("CENTER", f, "TOPLEFT", x, y)
    fil:SetAlpha(math.min(1, v * 3))
  end)
end
local function delie(b) if fil.b == b then fil.b = nil B.Anime(fil, "m_a", 0, 12, function() end) B.Tween(fil, "m_o", fil:GetAlpha(), 0, .2, function(_, v) if not fil.b then fil:SetAlpha(v) end end) end end

local function poseCase(e)
  local ok, id, vide = pcall(C_PaperDollInfo.GetInventorySlotInfo, e[1])
  if not ok or not id then return end
  local b = CreateFrame("Button", nil, f.pile)
  b:SetSize(588, HL)
  b.id, b.vide, b.titre, b.cx, b.cy = id, vide, e[2], e[3], e[4]
  -- Une chemise, un tabard ou un carquois absents ne manquent pas au personnage.
  b.compte_ = not ({ ShirtSlot = 1, TabardSlot = 1, AmmoSlot = 1, RangedSlot = 1, SecondaryHandSlot = 1 })[e[1]]
  B.Survol(b, nil, .22)
  b.fond = b:CreateTexture(nil, "BACKGROUND", nil, 1)
  b.fond:SetTexture(B.IMG .. "fuite") b.fond:SetAllPoints() b.fond:SetVertexColor(.03, .045, .06, .8)
  B.Masque(b, false, b.fond)
  b.c = B.Case(b, 42, HL)
  b.c:SetPoint("LEFT")
  -- Nom de l'emplacement.
  b.lieu_ = B.Texte(b, 16, "LEFT") b.lieu_:SetPoint("LEFT", 56, 0) b.lieu_:SetSize(106, 20) b.lieu_:SetWordWrap(false) b.lieu_:SetText(e[2]) b.lieu_:SetTextColor(.62, .69, .74)
  b.t = B.Texte(b, 18, "LEFT") b.t:SetPoint("LEFT", 164, 0) b.t:SetSize(370, 23) b.t:SetWordWrap(false)
  b.n = B.Texte(b, 18, "RIGHT", "SemiBold") b.n:SetPoint("RIGHT", -16, 0) b.n:SetTextColor(.82, .88, .91)
  b.etat = B.Texte(b, 15, "RIGHT") b.etat:SetPoint("RIGHT", -66, 0) b.etat:SetTextColor(1, .5, .42)
  b.usure = B.BarreRonde(b, B.ROUGE)
  b.usure:SetSize(60, 3)
  b.usure:SetPoint("BOTTOMLEFT", 156, 2)
  b:RegisterForClicks("LeftButtonUp")
  -- Infobulle sous les caractéristiques, pour ne masquer aucune liste.
  local function bulle() GameTooltip:SetOwner(b, "ANCHOR_NONE") GameTooltip:ClearAllPoints() GameTooltip:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1416, 56) if not GameTooltip:SetInventoryItem("player", id) then GameTooltip:SetText(_G[e[1]:upper()] or e[2]) end GameTooltip:Show() if GameTooltip_HideShoppingTooltips then GameTooltip_HideShoppingTooltips(GameTooltip) end end -- déjà portée : pas de comparaison avec elle-même
  local function prend() if SpellIsTargeting() then return end if not HandleModifiedItemClick(GetInventoryItemLink("player", id)) then PickupInventoryItem(id) end end
  b:HookScript("OnEnter", function()
    relie(b)
    if InCombatLockdown() then bulle() return end
    -- Clic droit : utiliser l'objet équipé (bijou, cape…).
    B.Prise(b, { type2 = "item", item = tostring(id), cible = true, entre = function() B.Allume(b, 1) relie(b) bulle() end, sort = function() B.Allume(b, 0) delie(b) GameTooltip:Hide() end, glisse = function() if not SpellIsTargeting() then PickupInventoryItem(id) end end, recoit = function() PickupInventoryItem(id) end, clic = function(c) if c == "LeftButton" then prend() end end })
  end)
  b:HookScript("OnLeave", function() if InCombatLockdown() then delie(b) GameTooltip:Hide() end end)
  b:SetScript("OnClick", prend)
  objets[#objets + 1] = b
  return b
end
local function niveauObjet(lien)
  local ok, n = pcall(C_Item.GetDetailedItemLevelInfo, lien)
  return ok and B.Connu(n) and n and n > 1 and n or nil
end
local function equipement()
  for _, b in ipairs(objets) do
    local t, lien = GetInventoryItemTexture("player", b.id), GetInventoryItemLink("player", b.id)
    local q = t and GetInventoryItemQuality("player", b.id)
    b.c.Met(t or b.vide, q)
    b.c.i:SetAlpha(t and 1 or .16)
    local id = t and GetInventoryItemID("player", b.id)
    b.t:SetText(t and (lien and lien:match("%[(.-)%]") or id and C_Item.GetItemNameByID(id)) or "Vide")
    if t then if q == 2 then b.t:SetTextColor(.57, .85, .53) else b.t:SetTextColor(B.Qualite(q)) end elseif b.compte_ then b.t:SetTextColor(.62, .63, .63) else b.t:SetTextColor(.5, .56, .6) end
    b.n:SetText(t and (lien or id) and niveauObjet(lien or id) or "")
    b.fond:SetAlpha(t and .2 or .08)
    local d, m = GetInventoryItemDurability(b.id)
    local use = d and m and m > 0 and d / m < .35
    b.usure:SetShown(use or false)
    b.etat:SetText(use and ("durabilité %d %%"):format(math.floor(100 * d / m)) or "") b.t:SetWidth(use and 242 or 370) if use then b.lieu_:SetTextColor(1, .5, .42) else b.lieu_:SetTextColor(.62, .69, .74) end
    if use then b.usure:SetMinMaxValues(0, m) b.usure:SetValue(d) end
  end
end
-- Le jeu calcule et rédige chaque statistique lui-même ; on ne fait que la lire.
local releve
local function stats()
  -- En combat le client masque ces valeurs, et la moitié des lignes disparaît : celles d'avant le combat restent.
  if releve and InCombatLockdown() then return releve end
  local l = {}
  for _, c in ipairs(PAPERDOLL_STATCATEGORIES) do
    if c.unit == nil or c.unit == "player" then
      local titre = true
      for _, s in ipairs(c.stats) do
        local ok, voir = pcall(function()
          if s.showFunc and not s.showFunc() then return false end
          brouillon.numericValue, brouillon.tooltip, brouillon.tooltip2, brouillon.tooltip3, brouillon.onEnterFunc = nil, nil, nil, nil, nil
          brouillon.Label:SetText("") brouillon.Value:SetText("")
          PAPERDOLL_STATINFO[s.stat].updateFunc(brouillon, "player")
          local v = brouillon.numericValue
          -- Sans arme à distance ou en main gauche, le jeu n'écrit rien : pas de ligne vide.
          local ecrit = brouillon.Label:GetText()
          return not (s.hideAt and B.Connu(v) and v == s.hideAt) and (issecretvalue(ecrit) or (ecrit or "") ~= "")
        end)
        if ok and voir then
          local n = brouillon.Label:GetText()
          if B.Connu(n) then n = n:gsub("%s*:%s*$", "") end
          local val = brouillon.Value:GetText()
          if B.Connu(val) and type(val) == "string" then val = val:gsub("(%d)%.(%d%d?%%)", "%1,%2"):gsub("|c[fF][fF][0-2]0[fF][fF][0-2]0", "|cff82e88b"):gsub("|cnGREEN_FONT_COLOR:", "|cff82e88b") end
          -- Une statistique que le jeu laisse sans nom ferait un trou dans la liste.
          if not B.Connu(n) or type(n) ~= "string" or n:find("%S") then
          if titre then l[#l + 1] = { titre = c.categoryName } titre = false end
          l[#l + 1] = { nom = n, val = val, a = brouillon.tooltip, b = brouillon.tooltip2, c = brouillon.tooltip3 }
          end
        elseif not ok then B.Note("statistique " .. s.stat, voir) end
      end
    end
  end
  if not InCombatLockdown() then releve = l end
  return l
end

-- Ligne avec jauge, commune aux compétences, réputations et monnaies.
local function ligneJauge(r)
  r.fond = r:CreateTexture(nil, "BACKGROUND", nil, 1)
  r.fond:SetTexture(B.IMG .. "fuite") r.fond:SetAllPoints() r.fond:SetVertexColor(.03, .045, .06, .8)
  B.Masque(r, false, r.fond)
  B.Survol(r, nil, .16)
  r.c = B.Case(r, 38, 32) r.c:SetPoint("LEFT", 12, 0)
  r.t = B.Texte(r, 18, "LEFT")
  r.v = B.Texte(r, 18, "RIGHT") r.v:SetPoint("RIGHT", -26, 0)
  r.j = B.BarreRonde(r, B.GLACE, nil, 40) r.j:SetSize(280, 8) r.j:SetPoint("RIGHT", -250, 0)
  r:SetScript("OnClick", function() if r.donnee and r.donnee.clic then r.donnee.clic() end end)
  r:HookScript("OnEnter", function() local d = r.donnee if d and d.aide and d.aide ~= "" then GameTooltip:SetOwner(r, "ANCHOR_RIGHT") GameTooltip:SetText(d.nom, 1, 1, 1) GameTooltip:AddLine(d.aide, .8, .85, .88, true) GameTooltip:Show() end end)
  r:HookScript("OnLeave", function() GameTooltip:Hide() end)
end
local function poseJauge(r, d)
  r.t:ClearAllPoints()
  r.t:SetPoint("LEFT", d.titre and 14 or d.icone and 62 or 26, d.titre and -4 or 0)
  r.t:SetFont(d.titre and B.POLICE:gsub("Medium", "Light") or B.POLICE, d.titre and 26 or 18, "")
  r.t:SetText(d.titre or d.nom)
  if d.titre then r.t:SetTextColor(B.GLACE[1], B.GLACE[2], B.GLACE[3]) else r.t:SetTextColor(1, 1, 1) end
  r.fond:SetAlpha(d.titre and 0 or .7)
  r.c:SetShown(d.icone ~= nil) if d.icone then r.c.Met(d.icone) end
  r.v:SetText(d.val or "")
  r.j:SetShown(d.max ~= nil)
  if d.max then
    r.j:SetMinMaxValues(0, math.max(1, d.max))
    -- La jauge se remplit à l'arrivée de la ligne.
    if (not r.vue or r.vue.nom ~= d.nom) and B.db.anims then B.Tween(r, "m_j", 0, 1, .9, function(_, v) if r.donnee == d then r.j:SetValue(d.n * v) end end, .15) else r.j:SetValue(d.n) end
    local c = d.couleur or B.GLACE
    r.j:SetStatusBarColor(c[1], c[2], c[3])
  end
  r.vue = d
end
local function competences()
  local l = {}
  for i = 1, C_SkillInfo.GetNumSkillLines() do
    local s = C_SkillInfo.GetSkillLineInfo(i)
    if s and s.isHeader then l[#l + 1] = { titre = s.name, clic = function() if s.isCollapsed then C_SkillInfo.ExpandSkillHeader(i) else C_SkillInfo.CollapseSkillHeader(i) end end }
    elseif s and s.skillLineCategoryID ~= 7 and (s.parentSkillLineID or 0) == 0 then
      local bonus = (s.modifier or 0) + (s.tempPoints or 0)
      l[#l + 1] = { nom = s.name, aide = s.description, n = s.rank, max = s.maxRank > 1 and s.maxRank or nil, val = s.maxRank > 1 and s.rank .. " / " .. s.maxRank .. (bonus > 0 and "  |cff8fe39a+" .. bonus .. "|r" or "") or "" }
    end
  end
  for i = #l, 1, -1 do if l[i].titre and (not l[i + 1] or l[i + 1].titre) and not l[i].clic then table.remove(l, i) end end
  return l
end
local TEINTES = { { .85, .25, .22 }, { .85, .35, .25 }, { .9, .55, .25 }, { .85, .8, .5 }, { .45, .78, .45 }, { .35, .78, .6 }, { .35, .72, .85 }, { .65, .55, .95 } }
local function reputations()
  local l = {}
  for i = 1, C_Reputation.GetNumFactions() do
    local r = C_Reputation.GetFactionDataByIndex(i)
    if r then
      if r.isHeader and not r.isHeaderWithRep then
        l[#l + 1] = { titre = r.name .. (r.isCollapsed and "  +" or ""), clic = function() if r.isCollapsed then C_Reputation.ExpandFactionHeader(i) else C_Reputation.CollapseFactionHeader(i) end end }
      else
        local bas, haut = r.currentReactionThreshold, r.nextReactionThreshold
        l[#l + 1] = { nom = r.name, aide = r.description, n = r.currentStanding - bas, max = math.max(1, haut - bas), couleur = TEINTES[r.reaction] or TEINTES[4],
          val = (_G["FACTION_STANDING_LABEL" .. r.reaction] or "") .. (haut > bas and "   |cff8fa0aa" .. r.currentStanding - bas .. " / " .. haut - bas .. "|r" or ""), clic = function() C_Reputation.SetWatchedFactionByID(r.isWatched and 0 or r.factionID) end }
      end
    end
  end
  return l
end
local function honneur()
  local p, l = C_MajorFactions.GetMajorFactionProgressionInfo(HONNEUR), {}
  if not p then return { { nom = "Pas encore de rang d'honneur." } } end
  l[1] = { titre = "Rang " .. p.renownLevel .. (p.maxLevel and p.maxLevel > 0 and " sur " .. p.maxLevel or "") }
  if (p.renownLevelThreshold or 0) > 0 then l[2] = { nom = "Vers le rang suivant", n = p.renownReputationEarned, max = p.renownLevelThreshold, couleur = { .9, .55, .3 }, val = p.renownReputationEarned .. " / " .. p.renownLevelThreshold } end
  local v = GetPVPLifetimeStats and GetPVPLifetimeStats()
  if v then l[#l + 1] = { nom = "Victoires honorables", val = BreakUpLargeNumbers(v) } end
  return l
end
local function monnaies()
  local l = {}
  for i = 1, C_CurrencyInfo.GetCurrencyListSize() do
    local m = C_CurrencyInfo.GetCurrencyListInfo(i)
    if m and m.isHeader then l[#l + 1] = { titre = m.name }
    elseif m then l[#l + 1] = { nom = m.name, aide = m.description, icone = m.iconFileID, val = BreakUpLargeNumbers(m.quantity) .. (m.maxQuantity > 0 and " / " .. BreakUpLargeNumbers(m.maxQuantity) or "") } end
  end
  if #l == 0 then l[1] = { nom = "Aucune monnaie pour l'instant." } end
  return l
end
local VUES = { false, competences, reputations, honneur, monnaies }

-- Le serveur nomme lui-même les deux premières valeurs (vie, ressource) : elles s'affichent en grand.
local function chiffres(l, neuf)
  local k = 0
  for _, d in ipairs(l) do
    if not d.titre and k < 2 then
      k = k + 1
      f.grands[k].t:SetText(d.nom)
      if neuf then B.Compte(f.grands[k].v, d.val) else f.grands[k].v:SetText(d.val or "") end
      d.grand = true
    end
  end
  local r, titre = {}, nil
  for _, d in ipairs(l) do if d.titre then titre = d elseif not d.grand then if titre then r[#r + 1] = titre titre = nil end r[#r + 1] = d end end
  return r
end
local function maj(_, neuf)
  local i = f.segments.choisi or 1
  f.Montre(f.pile, i == 1) f.pile:SetShown(i == 1)
  f.Montre(f.chiffres, i == 1 and not (B.fenetres.sacs and B.fenetres.sacs.temoin:IsShown()))
  f.liste:SetShown(i ~= 1)
  if i == 1 then
    equipement()
    f.stats.Donne(chiffres(stats(), neuf), neuf and .25)
    -- Recharger le modèle relance son animation : seulement à l'ouverture, ou si l'apparence change.
    local s = GetShapeshiftForm() or 0 for k = 1, 19 do s = s .. "," .. (GetInventoryItemID("player", k) or 0) end
    if neuf or s ~= f.apparence then f.apparence = s f.heros.Montre() end
  else f.liste.Donne(VUES[i](), neuf) end
  local _, c = UnitClass("player")
  local k = RAID_CLASS_COLORS[c]
  f.titre:SetText(B.NomComplet())
  if k then f.socle.Teinte(.3 + k.r * .7, .3 + k.g * .7, .3 + k.b * .7) f.halo:SetVertexColor(k.r, k.g, k.b, .3) end
  f.detail:SetText("Niveau " .. UnitLevel("player") .. "   " .. (UnitClass("player")))
  -- Un nom long rétrécit : le niveau et la classe ne passent pas sous la colonne d'équipement.
  if f.titre.SetTextScale then
    f.titre:SetTextScale(1)
    f.titre:SetTextScale(math.max(.5, math.min(1, (600 - f.detail:GetStringWidth()) / math.max(1, f.titre:GetStringWidth()))))
  end
end

B.ModuleFenetre("personnage", function()
  local G = B.GLACE
  f = B.Fen({ cle = "perso", titre = "Personnage", scene = "plein", maj = B.Garde("personnage", maj),
    ouvre = function() f.Revele() f.heros.Tourne() f.socle.Nait() for i, b in ipairs(objets) do b.m_e = 0 B.Tween(b, "m_e", 0, 1, .5, b.Entre, .12 + i * .024) end end,
    evs = { "PLAYER_EQUIPMENT_CHANGED", "UPDATE_INVENTORY_DURABILITY", "UNIT_STATS", "COMBAT_RATING_UPDATE", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "UPDATE_FACTION", "CURRENCY_DISPLAY_UPDATE", "PLAYER_REGEN_ENABLED", "BAG_UPDATE_DELAYED" } })
  brouillon = CreateFrame("Frame") brouillon:Hide()
  brouillon.Label, brouillon.Value = B.Texte(brouillon, 12), B.Texte(brouillon, 12)
  local bs = f.Bloc(700, 40, "TOPLEFT", 122, -178, { dx = -50, delai = .06 })
  f.segments = B.Segments(bs, { "Équipement", "Compétences", "Réputations", "Honneur", "Monnaies" }, function() B.LachePrise() maj(nil, true) end)
  f.segments:SetPoint("TOPLEFT")
  f.segments.Va(1, true)
  -- Le héros.
  local bh = f.Bloc(760, 800, "TOPLEFT", 40, -230, { dx = -90, duree = .8 })
  f.halo = B.Lumiere(bh, "lueur", 1100, 1100, G, .3, "BACKGROUND") f.halo:SetPoint("CENTER", 0, 20)
  f.socle = B.Socle(bh, 520, G) f.socle:SetPoint("BOTTOM", 0, 48) f.socle.force = .85
  f.heros = B.Modele(bh, 682, 836, "player", 68) f.heros:SetPoint("BOTTOM", 0, 56)
  f.heros:SetFrameLevel(bh:GetFrameLevel() + 3)
  bs:SetFrameLevel(f.heros:GetFrameLevel() + 12) -- le personnage déborde sur les onglets : ils passent devant et gardent leurs clics
  f.heros.x, f.heros.y = 110, -214
  if B.PagePersos then
    local bp = f.Bloc(420, 48, "TOPLEFT", 118, -958, { dy = -24, delai = .2 })
    B.Bouton(bp, 180, 42, "Ensembles", function() if B.PageEnsembles then f.temoin:Hide() B.PageEnsembles() end end):SetPoint("LEFT", 232, 0)
    B.Bouton(bp, 220, 42, "Mes personnages", function() f.temoin:Hide() B.PagePersos() end):SetPoint("LEFT")
    bp:SetFrameLevel(f.heros:GetFrameLevel() + 12)
  end
  -- Animation d'apparition du modèle.
  local jour = CreateFrame("Frame", nil, bh) jour:SetAllPoints(f.heros) jour:SetFrameLevel(f.heros:GetFrameLevel() + 6)
  local fin_, brume = B.Lumiere(jour, "rayon", 700, 960, { 1, 1, 1 }, 1, "OVERLAY"), B.Lumiere(jour, "lueur", 620, 1000, G, 1, "OVERLAY")
  fin_:SetAlpha(0) brume:SetAlpha(0)
  function f.Revele()
    if not B.db.anims then return end
    B.Tween(jour, "m_r", 0, 1, .8, function(_, v)
      local s = math.sin(v * math.pi)
      fin_:SetPoint("CENTER", -330 + 660 * v, 0) fin_:SetAlpha(s * .8)
      brume:SetPoint("CENTER", -400 + 660 * v, 0) brume:SetAlpha(s * .35)
      f.heros:SetAlpha(math.max(0, math.min(1, v * 2 - .5)))
    end, .08, B.Douce)
    f.heros:SetAlpha(0)
  end
  -- L'équipement : une colonne droite, emplacement puis objet. Seules les tranches gardent la coupe.
  f.pile = f.Bloc(596, 900, "TOPLEFT", 744, -138, { duree = .2 })
  B.Nuit(f.pile, 760, 1020, -70, 60, .68)
  local y = 0
  for _, e in ipairs(EMPLACEMENTS) do
    if type(e) == "string" then
      if y > 0 then y = y + 30 end
      local t = B.Texte(f.pile, 14, "LEFT") t:SetPoint("BOTTOMLEFT", f.pile, "TOPLEFT", 26, -y + 4) t:SetText(e) t:SetTextColor(G[1], G[2], G[3])
    else
      local b = poseCase(e)
      if b then
        local x = 26
        b.px, b.py = 744 + x, -138 - y
        local haut = y
        function b.Entre(_, v) b:SetPoint("TOPLEFT", x + 50 * (1 - v), -haut) b:SetAlpha(v) end
        b.Entre(nil, 1)
        y = y + PAS
      end
    end
  end
  -- Les chiffres.
  f.chiffres = f.Bloc(400, 720, "TOPLEFT", 1420, -290, { dx = 70, delai = .16 })
  B.Nuit(f.chiffres, 660, 980, -120, 110, .86)
  f.grands = {}
  for i = 1, 2 do
    local g = { t = B.Texte(f.chiffres, 18, "LEFT"), v = B.Texte(f.chiffres, 52, "LEFT", "Light") }
    g.t:SetPoint("TOPLEFT", (i - 1) * 190, 0) g.t:SetTextColor(.82, .88, .91)
    g.v:SetPoint("TOPLEFT", (i - 1) * 190 - 2, -18)
    f.grands[i] = g
  end
  local trait = B.Lumiere(f.chiffres, "fuite", 380, 2, G, .8) trait:SetPoint("TOPLEFT", 0, -88)
  f.stats = B.Liste(f.chiffres, 390, 616, 28, function(r)
    r.Label, r.Value = B.Texte(r, 18, "LEFT"), B.Texte(r, 19, "RIGHT", "SemiBold")
    r.Value:SetPoint("RIGHT", -10, 0)
    B.Survol(r, nil, .14)
    r:HookScript("OnEnter", function()
      local d = r.donnee
      if not d or not d.a then return end
      GameTooltip:SetOwner(r, "ANCHOR_LEFT") GameTooltip:SetText(d.a)
      for _, x in ipairs({ d.b or false, d.c or false }) do if x then GameTooltip:AddLine(x, .8, .85, .88, true) end end
      GameTooltip:Show()
    end)
    r:HookScript("OnLeave", function() GameTooltip:Hide() end)
  end, function(r, d)
    r.Label:ClearAllPoints() r.Label:SetPoint("LEFT", d.titre and 0 or 10, d.titre and -6 or 0)
    r.Label:SetText(d.titre or d.nom) r.Value:SetText(d.val or "")
    if d.titre then r.Label:SetTextColor(G[1], G[2], G[3]) else r.Label:SetTextColor(.8, .85, .88) end
  end)
  f.stats:SetPoint("TOPLEFT", 0, -106)
  local bl = f.Bloc(900, 700, "TOPLEFT", 760, -270, { duree = .3 })
  f.liste = B.Liste(bl, 900, 690, 46, ligneJauge, poseJauge, 1, 7, true)
  f.liste:SetPoint("TOPLEFT")
  -- Le fil de lumière, au-dessus de tout.
  fil = CreateFrame("Frame", nil, f)
  fil:SetAllPoints() fil:SetFrameLevel(f:GetFrameLevel() + 20) fil:SetAlpha(0)
  fil.l = {}
  for i, e in ipairs({ 6, 1.6 }) do local l = fil:CreateLine(nil, "OVERLAY") l:SetThickness(e) l:SetColorTexture(G[1], G[2], G[3], i == 1 and .16 or .95) fil.l[i] = l end
  fil.p = B.Lumiere(fil, "point", 46, 46, G, 1, "OVERLAY")
  fil:SetScript("OnUpdate", function() if fil.b then local s = 44 + 10 * math.sin(GetTime() * 7) fil.p:SetSize(s, s) end end)
  -- Animation d'équipement, de la couleur de rareté de l'objet.
  local g = CreateFrame("Frame", nil, f) g:SetAllPoints() g:SetFrameLevel(f:GetFrameLevel() + 19)
  local grain, tache, anneaux = B.Lumiere(g, "point", 60, 60, G, 1, "OVERLAY"), B.Lumiere(g, "lueur", 10, 10, G, 1, "OVERLAY"), {}
  for i = 1, 3 do anneaux[i] = B.Lumiere(g, "orbitefuite", 10, 10, G, 1, "OVERLAY", i) anneaux[i]:SetAlpha(0) end
  grain:SetAlpha(0) tache:SetAlpha(0)
  local e = CreateFrame("Frame")
  e:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
  -- Dernier instant où le jeu donne encore les valeurs : la page ouverte pendant le combat montre celles-ci.
  local garde = CreateFrame("Frame") garde:RegisterEvent("PLAYER_REGEN_DISABLED")
  garde:SetScript("OnEvent", B.Garde("statistiques avant combat", function()
    local vieux = releve
    if not vieux or InCombatLockdown() then return end
    local l = stats()
    local sur = #l >= #vieux - 3
    for _, x in ipairs(l) do if issecretvalue(x.val) then sur = false end end
    if not sur then releve = vieux end
  end))
  e:SetScript("OnEvent", B.Garde("matérialisation", function(_, _, id, vide)
    if vide or not B.db.anims or not f.temoin:IsShown() or (f.segments.choisi or 1) ~= 1 then return end
    for _, b in ipairs(objets) do if b.id == id then
      local z, r, v, bl = f.heros, B.Qualite(GetInventoryItemQuality("player", id))
      local x1, y1, x0, y0 = z.x + z:GetWidth() * b.cx, z.y - z:GetHeight() * b.cy, b.px + 20, b.py - HL / 2
      for _, t in ipairs({ grain, tache, anneaux[1], anneaux[2], anneaux[3] }) do t:SetVertexColor(r, v, bl, 1) end
      B.Tween(g, "m_g", 0, 1, .85, function(_, k)
        local a, q = math.min(1, k / .26), math.max(0, (k - .26) / .74)
        grain:SetPoint("CENTER", f, "TOPLEFT", x0 + (x1 - x0) * a * a, y0 + (y1 - y0) * a * a) grain:SetAlpha(q == 0 and 1 or 0)
        local s = B.Sortie(q)
        tache:SetPoint("CENTER", f, "TOPLEFT", x1, y1) tache:SetSize(120 + 260 * s, 120 + 260 * s) tache:SetAlpha(q > 0 and (1 - q) or 0)
        for i, t in ipairs(anneaux) do t:SetPoint("CENTER", f, "TOPLEFT", x1, y1) local d = 40 + (90 + 60 * i) * s t:SetSize(d, d) t:SetRotation((i % 2 == 0 and -1 or 1) * (2 + i) * q) t:SetAlpha(q > 0 and (1 - q) or 0) end
      end, 0, function(k) return math.min(1, k) end)
    end end
  end))
  B.Origine(f, CharacterMicroButton)
end)
