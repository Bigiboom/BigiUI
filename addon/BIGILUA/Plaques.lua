local _, B = ...
-- Barres au-dessus des ennemis : nom, niveau, vie, incantation, effets du joueur au-dessus, améliorations à droite.
local L, H = 168, 14
local plaques, actives = setmetatable({}, { __mode = "k" }), {}

local function vie(c)
  B.Vie(c.vie, UnitHealth(c.unite), UnitHealthMax(c.unite))
  c.pct:SetFormattedText("%.0f %%", UnitHealthPercent(c.unite, true, CurveConstants.ScaleTo100))
end
local MENACE = { 1, .58, .15 }
B.MENACE = MENACE
local function identite(c)
  local u = c.unite
  local r, g, b = B.Couleur(u)
  -- En groupe : orange quand l'ennemi vise le joueur.
  local m = B.db.plaqueMenace and IsInGroup() and UnitThreatSituation("player", u)
  if m and B.Connu(m) and m >= 2 then r, g, b = unpack(B.Teinte("menace", MENACE)) end
  c.vie:SetStatusBarColor(r, g, b)
  c.nom:SetText(UnitName(u))
  local n, e = UnitLevel(u), UnitClassification(u)
  local d = n > 0 and GetQuestDifficultyColor(n) or { r = 1, g = .3, b = .25 }
  c.niv:SetText((n < 0 and "??" or n) .. (e ~= "normal" and e ~= "minus" and e ~= "trivial" and "+" or ""))
  c.niv:SetTextColor(d.r, d.g, d.b)
  B.Marque(c.marque, u)
end
local function presence(c, v) c.corps:SetAlpha(v) end
local function anneau(c, v)
  c.vise:SetAlpha(math.max(0, math.min(1, v))) c.corps:SetScale(B.db.plaqueGrossit and 1 + .14 * v or 1)
  c.lames[1]:SetPoint("RIGHT", c.vise, "LEFT", -1 - 26 * (1 - v), 0) c.lames[2]:SetPoint("LEFT", c.vise, "RIGHT", 1 + 26 * (1 - v), 0)
end
local function cible(c)
  local v = UnitIsUnit(c.unite, "target")
  v = B.Connu(v) and v or false
  -- La cible grandit et s'entoure ; les autres s'effacent un peu.
  if v then B.Ressort(c, "m_c", 1, anneau, 380, 22) else B.Anime(c, "m_c", 0, 16, anneau) end
  B.Anime(c, "m_a", (v or not UnitExists("target")) and 1 or B.db.plaqueAutres, 12, presence)
end

local function cree(p)
  local c = CreateFrame("Frame", nil, p)
  c.auras = {}
  c:SetSize(L, H)
  c:SetPoint("CENTER", p, "CENTER")
  -- Seul le dessin grandit : les effets gérés par le jeu restent en place.
  c.corps = CreateFrame("Frame", nil, c)
  c.corps:SetSize(L, H)
  c.corps:SetPoint("CENTER")
  local k = c.corps
  c.m_c, c.m_a = 0, 0
  B.SurDecor(c)
  B.Ombre(k, .5)
  B.Lamelle(k, .02, .03, .04, .92)
  c.vie = B.BarreRonde(k, B.ROUGE, 3, 30)
  c.vie:SetPoint("TOPLEFT", 2, -2)
  c.vie:SetSize(L - 4, H - 4)
  c.vie:SetFrameLevel(k:GetFrameLevel() + 3)
  B.Trainee(c.vie, 3)
  local t = CreateFrame("Frame", nil, k)
  t:SetAllPoints()
  t:SetFrameLevel(c.vie:GetFrameLevel() + 2)
  c.niv = B.Texte(t, 13, "LEFT") c.niv:SetPoint("BOTTOMLEFT", t, "TOPLEFT", 3, 2)
  c.pct = B.Texte(t, 12, "CENTER") c.pct:SetPoint("CENTER", 0, 0)
  c.nom = B.Texte(t, 14, "LEFT") c.nom:SetHeight(16) c.nom:SetWordWrap(false)
  c.nom:SetPoint("BOTTOMLEFT", c.niv, "BOTTOMRIGHT", 5, 0) c.nom:SetPoint("BOTTOMRIGHT", t, "TOPRIGHT", -2, 2)
  c.niv:SetShown(B.db.plaqueNiveau) c.nom:SetShown(B.db.plaqueNom) c.pct:SetShown(B.db.plaquePct)
  c.marque = t:CreateTexture(nil, "OVERLAY")
  c.marque:SetTexture([[Interface\TargetingFrame\UI-RaidTargetingIcons]])
  c.marque:SetSize(24, 24)
  c.marque:SetPoint("RIGHT", t, "LEFT", -6, 2)
  c.vise = CreateFrame("Frame", nil, t)
  c.vise:SetPoint("TOPLEFT", -2, 2)
  c.vise:SetPoint("BOTTOMRIGHT", 2, -2)
  -- Marqueurs de cible de chaque côté.
  c.lames = {}
  for i = 1, 2 do
    local x = CreateFrame("Frame", nil, c.vise)
    x:SetSize(8, H + 12)
    B.Lamelle(x, .557, .863, .91, 1)
    B.Lumiere(x, "lueur", 46, 60, B.GLACE, .7, "BACKGROUND"):SetPoint("CENTER")
    c.lames[i] = x
  end
  anneau(c, 0)
  B.BarreSort(c, L, 18, 13, -5)
  B.Garde("effets sur les plaques", function()
    local D = B.db
    if D.plaqueDebuffs > 0 then B.Auras(c, "target", true, { { filtre = "HARMFUL|PLAYER", taille = D.plaqueTaille, max = D.plaqueDebuffs } }, false, { "BOTTOMLEFT", "TOPLEFT", 0, 24, math.max(L, D.plaqueTaille * 7) }) end
    if D.plaqueBuffs > 0 then B.Auras(c, "target", true, { { filtre = "HELPFUL", taille = math.floor(D.plaqueTaille * .77), max = D.plaqueBuffs } }, false, { "LEFT", "RIGHT", 28, 0, D.plaqueTaille * 4 }) end
  end)()
  return c
end

local function ajoute(u)
  local p = C_NamePlate.GetNamePlateForUnit(u)
  if not p then return end
  local c, d = plaques[p], p.UnitFrame
  local mienne = UnitCanAttack("player", u) and not UnitNameplateShowsWidgetsOnly(u) and not UnitIsGameObject(u)
  if not mienne then
    actives[u] = nil
    if c then c:Hide() end
    if d then d:SetAlpha(1) end
    return
  end
  if not c then c = cree(p) plaques[p] = c end
  c.unite, c.origine = u, d
  actives[u] = c
  for _, a in ipairs(c.auras) do a:SetUnit(u) end
  if d then
    -- L'icône d'interaction et les jauges spéciales du jeu restent visibles.
    for _, k in ipairs({ "WidgetContainer", "SoftTargetFrame" }) do if d[k] then d[k]:SetIgnoreParentAlpha(true) end end
    d:SetAlpha(0)
  end
  c.m_a = 0
  presence(c, 0)
  identite(c) vie(c) cible(c) B.Incante(c)
  c:Show()
  B.Note("vie des ennemis", "affichée")
end

-- Sans ce réglage du jeu, aucune barre n'existe au-dessus des monstres : sur un client neuf il est coupé.
local VOULU = { nameplateShowEnemies = "1", nameplateShowAll = "1", nameplateMaxDistance = "41", nameplateMinAlpha = "1", nameplateMinScale = "1", nameplateMaxScale = "1", nameplateSelectedScale = "1" }
local function regle(portee)
  if InCombatLockdown() then return false end
  local n = 0
  for k, v in pairs(portee and { nameplateMaxDistance = VOULU.nameplateMaxDistance } or VOULU) do
    local ok, a = pcall(C_CVar.GetCVar, k)
    if ok and a ~= nil and tonumber(a) ~= tonumber(v) and pcall(C_CVar.SetCVar, k, v) then n = n + 1 end
  end
  B.Note("réglages des plaques", n .. " corrigés")
  return true
end

B.modules[#B.modules + 1] = { "plaques de nom", function()
  L, H = B.db.plaqueLarge, B.db.plaqueHaut
  VOULU.nameplateMaxDistance = tostring(B.db.plaqueDistance)
  -- Posés une seule fois par personnage, puis à chaque changement de portée : le choix du joueur dans les options du jeu est ensuite gardé.
  if type(BIGILUA_DB.plaquesPosees) ~= "table" then BIGILUA_DB.plaquesPosees = {} end
  local deja, cle = BIGILUA_DB.plaquesPosees, B.CleProfil()
  local pose = regle
  regle = function() if deja[cle] == B.db.plaqueDistance then return true end local ok = pose(deja[cle] ~= nil) if ok then deja[cle] = B.db.plaqueDistance end return ok end
  local regles = regle()
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED", "RAID_TARGET_UPDATE", "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_NAME_UPDATE", "UNIT_FACTION", "UNIT_LEVEL", "UNIT_THREAT_LIST_UPDATE", "PLAYER_REGEN_ENABLED" }) do e:RegisterEvent(n) end
  for _, n in ipairs(B.EV_SORT) do e:RegisterEvent("UNIT_SPELLCAST_" .. n) end
  e:SetScript("OnEvent", B.Garde("plaques de nom", function(_, n, u)
    if n == "NAME_PLATE_UNIT_ADDED" then ajoute(u) return end
    if n == "PLAYER_REGEN_ENABLED" then if not regles then regles = regle() end return end
    if n == "PLAYER_TARGET_CHANGED" then for _, c in pairs(actives) do cible(c) end return end
    if n == "RAID_TARGET_UPDATE" then for _, c in pairs(actives) do identite(c) end return end
    local c = actives[u]
    if not c then return end
    if n == "NAME_PLATE_UNIT_REMOVED" then
      actives[u] = nil
      c:Hide()
      if c.origine then c.origine:SetAlpha(1) end
    elseif n:find("SPELLCAST") then B.Incante(c)
    elseif n:find("HEALTH") then vie(c)
    elseif n == "UNIT_FACTION" then ajoute(u)
    else identite(c) end
  end))
  -- Blizzard remet parfois la sienne : on la réefface.
  C_Timer.NewTicker(.3, B.Garde("plaques d'origine", function() for _, c in pairs(actives) do if c.origine then c.origine:SetAlpha(0) end end end))
end }
