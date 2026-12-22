local _, B = ...
-- Groupe, raid, focus, familier : le même petit cadre partout, cliquable en combat.
local connu = B.Connu
local tous = {}

local function vie(c)
  local u = c.u
  local v, m = UnitHealth(u), UnitHealthMax(u)
  B.Vie(c.vie, v, m)
  c.soin:SetMinMaxValues(0, m)
  c.soin:SetValue(UnitGetIncomingHeals(u) or 0)
  c.blesse = B.Blesse(v, m)
  local etat = not UnitIsConnected(u) and "Déconnecté" or UnitIsDeadOrGhost(u) and "Mort"
  B.MajBouclier(c, u, etat)
  c.vie:SetAlpha(etat and 0 or 1)
  c.soin:SetAlpha(etat and 0 or .5)
  c.fond:SetVertexColor(etat and .08 or .34, etat and .09 or .08, etat and .1 or .09, .88)
  if c.energie then c.energie:SetAlpha(etat and 0 or 1) end
  for _, a in ipairs(c.auras) do a:SetAlpha(etat and 0 or 1) end
  c.alerte:SetAlpha(etat and 0 or UnitHealthPercent(u, true, B.CRITIQUE))
  c.pct:SetAlpha(etat and 1 or UnitHealthPercent(u, true, B.ENTAME))
  if etat then c.pct:SetText(etat) else c.pct:SetFormattedText("%.0f %%", UnitHealthPercent(u, true, CurveConstants.ScaleTo100)) end
end
local function energie(c)
  if not c.energie then return end
  local m = UnitPowerMax(c.u)
  c.energie:SetMinMaxValues(0, m)
  c.energie:SetValue(UnitPower(c.u), Enum.StatusBarInterpolation.ExponentialEaseOut)
end
local function identite(c)
  local u = c.u
  local r, g, b = B.Couleur(u)
  -- Vie en gris, vie manquante en rouge sombre. Couleur de classe sur le liseré et le nom.
  c.classe:SetVertexColor(r, g, b, 1)
  c.nom:SetTextColor(.72 + r * .28, .72 + g * .28, .72 + b * .28)
  c.nom:SetText(UnitName(u))
  if c.energie then
    local _, t = UnitPowerType(u)
    local p = connu(t) and PowerBarColor[t]
    if t == "MANA" or not p then c.energie:SetStatusBarColor(.2, .42, .74) else c.energie:SetStatusBarColor(p.r * .9, p.g * .9, p.b * .9) end
  end
  local i = GetRaidTargetIndex(u)
  c.marque:SetShown(i ~= nil)
  if i ~= nil then c.marque:SetSpriteSheetCell(i, 4, 4) end
end
local function tout(c)
  if not UnitExists(c.u) then return end
  identite(c) vie(c) energie(c)
  c.portrait.Maj()
  if c.sort then B.Incante(c) end
end

local PL = 48 -- largeur du portrait, à gauche de la barre
local PR = 36 -- en raid : dans la case, à droite de la vie
local function unite(parent, u, l, h, petit)
  local c = CreateFrame("Button", "BIGILUAUnite_" .. u, parent, "SecureUnitButtonTemplate")
  c.u, c.unite, c.auras = u, u, {}
  c:SetSize(l, h)
  c:RegisterForClicks("AnyUp")
  c:SetAttribute("unit", u)
  c:SetAttribute("type1", "target")
  c:SetAttribute("type2", "togglemenu")
  c.fond = B.Lamelle(c, .34, .08, .09, .88)
  if petit then
    c.portrait = B.Portrait(c, u, PR, h, { sens = -1, raid = true })
    c.portrait:SetPoint("RIGHT")
    c.portrait:SetFrameLevel(c:GetFrameLevel() + 2)
  else
    c.portrait = B.Portrait(c, u, PL, h + 12, { sens = 1 })
    c.portrait:SetPoint("BOTTOMRIGHT", c, "BOTTOMLEFT", 7, 0)
    c:SetHitRectInsets(-PL + 7, 0, 0, 0)
  end
  local e = petit and 0 or 4
  local lv = petit and l - PR + 6 or l
  c.vie = B.Barre(c, { .2, .27, .33 })
  c.vie:SetPoint("TOPLEFT")
  c.vie:SetSize(lv, h - e)
  c.alerte = c.vie:CreateTexture(nil, "ARTWORK", nil, 1)
  c.alerte:SetAllPoints(c.vie:GetStatusBarTexture())
  c.alerte:SetColorTexture(.9, .2, .16, 1)
  local decoupe = B.Masque(c, false, c.vie:GetStatusBarTexture(), c.alerte)
  B.Bouclier(c, c.vie, 3, decoupe)
  -- Soins en route : la suite de la vie, en plus clair.
  local bord = CreateFrame("Frame", nil, c)
  bord:SetAllPoints(c.vie)
  bord:SetClipsChildren(true)
  c.soin = B.Barre(bord, { .5, 1, .65 })
  c.soin:SetSize(lv, h - e)
  c.soin:GetStatusBarTexture():AddMaskTexture(decoupe)
  c.soin:SetPoint("LEFT", c.vie:GetStatusBarTexture(), "RIGHT")
  c:SetClipsChildren(false)
  if e > 0 then
    c.energie = B.Barre(c, B.GLACE)
    c.energie:SetPoint("BOTTOMLEFT", 8, 2)
    c.energie:SetSize(l - 16, 3)
  end
  local t = CreateFrame("Frame", nil, c)
  t:SetAllPoints()
  t:SetFrameLevel(c:GetFrameLevel() + 6)
  local lc = CreateFrame("Frame", nil, t)
  lc:SetPoint("LEFT", 3, 0)
  lc:SetSize(math.max(7, h * .26), h - 10)
  c.classe = B.Lamelle(lc, 1, 1, 1, 1, "OVERLAY")
  c.nom = B.Texte(t, petit and 12 or 14, "LEFT")
  c.nom:SetPoint(petit and "TOPLEFT" or "LEFT", 13, petit and -3 or 1)
  c.nom:SetSize(l - (petit and 38 or 100), 16)
  c.nom:SetWordWrap(false)
  c.pct = B.Texte(t, petit and 12 or 14, "RIGHT")
  c.pct:SetPoint(petit and "BOTTOMRIGHT" or "RIGHT", -6, petit and 2 or 1)
  c.marque = t:CreateTexture(nil, "OVERLAY")
  c.marque:SetTexture([[Interface\TargetingFrame\UI-RaidTargetingIcons]])
  c.marque:SetSize(16, 16)
  c.marque:SetPoint("CENTER", c, "TOP")
  c.pret = B.Texte(t, 14, "CENTER")
  c.pret:SetPoint("CENTER")
  c.vise = CreateFrame("Frame", nil, t)
  c.vise:SetSize(h * .26, h + 8)
  c.vise:SetPoint("RIGHT", c, "LEFT", petit and 6 or 9 - PL, 0)
  B.Lamelle(c.vise, .557, .863, .91, 1)
  B.Lumiere(c.vise, "lueur", h * 1.6, h * 2, B.GLACE, .8, "BACKGROUND"):SetPoint("CENTER")
  c.vise:Hide()
  c:SetScript("OnEnter", function(s) c.survol = true GameTooltip_SetDefaultAnchor(GameTooltip, s) GameTooltip:SetUnit(u) end)
  c:SetScript("OnLeave", function() c.survol = false GameTooltip:Hide() end)
  for _, n in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_CONNECTION", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_FACTION" }) do c:RegisterUnitEvent(n, u) end
  c:SetScript("OnEvent", B.Garde("cadre " .. u, function(_, n)
    if not UnitExists(u) then return end
    if n:find("HEAL") or n == "UNIT_CONNECTION" then vie(c) elseif n == "UNIT_POWER_UPDATE" or n == "UNIT_MAXPOWER" then energie(c) else tout(c) end
  end))
  RegisterUnitWatch(c)
  tous[#tous + 1] = c
  return c
end

B.modules[#B.modules + 1] = { "groupe et raid", function()
  local r = B.Racine("BIGILUAGroupeRacine", "tailleGroupe", "groupe")
  local groupes = {}
  local function bloc(nom, condition)
    local g = CreateFrame("Frame", nom, r, "SecureFrameTemplate")
    g:SetPoint("TOPLEFT", r, "TOPLEFT", 40, -300)
    RegisterStateDriver(g, "visibility", condition)
    g.o, g.l = 0, {}
    groupes[#groupes + 1] = g
    return g
  end
  B.Poignee("groupe", "Groupe et raid", r, "TOPLEFT", 40, -300, 540, 220)
  local g = bloc("BIGILUAGroupe", "[group:raid]hide;[group:party]show;hide")
  g:SetSize(210, 250)
  for i = 1, 4 do
    local c = unite(g, "party" .. i, 200, 40)
    c:SetPoint("TOPLEFT", PL - 4, -(i - 1) * 58)
    g.l[i] = c
    -- À droite : effets négatifs, puis effets lancés par le joueur.
    B.Garde("effets du groupe", function()
      B.Auras(c, c.u, false, { { filtre = "HARMFUL", taille = 28, max = 5 }, { filtre = "HELPFUL|PLAYER", taille = 18, max = 5 } }, false, { "TOPLEFT", "TOPRIGHT", 6, -4, 260 })
    end)()
  end
  local d = bloc("BIGILUARaid", "[group:raid]show;hide")
  d:SetSize(8 * 108, 5 * 42)
  for i = 1, 40 do
    local c = unite(d, "raid" .. i, 104, 38, true)
    c:SetPoint("TOPLEFT", math.floor((i - 1) / 5) * 108, -((i - 1) % 5) * 42)
    d.l[i] = c
    B.Garde("effets du raid", function()
      B.Auras(c, c.u, true, { { filtre = "HARMFUL|RAID", taille = 18, max = 1 }, { filtre = "HELPFUL|PLAYER", taille = 14, max = 1 } }, false, { "BOTTOMLEFT", "BOTTOMLEFT", 7, 1, 90 })
    end)()
  end

  local x = B.Racine("BIGILUAFocus", "tailleCadres", "focus")
  local focus = unite(x, "focus", 200, 34)
  focus:SetPoint("BOTTOMLEFT", x, "BOTTOM", 300, 450)
  B.Poignee("focus", "Focus", x, "BOTTOMLEFT", 300, 450, 200, 34)
  B.BarreSort(focus, 200, 20, 13, -3)
  local s = CreateFrame("Frame")
  for _, n in ipairs(B.EV_SORT) do s:RegisterUnitEvent("UNIT_SPELLCAST_" .. n, "focus") end
  s:SetScript("OnEvent", B.Garde("incantation du focus", function() B.Incante(focus) end))
  local y = B.Racine("BIGILUAFamilier", "tailleCadres", "familier")
  local pet = unite(y, "pet", 168, 28)
  pet:SetPoint("BOTTOMRIGHT", y, "BOTTOM", -610, 300)
  B.Poignee("familier", "Familier", y, "BOTTOMRIGHT", -610, 300, 168, 28)
  groupes[#groupes + 1] = { l = { pet }, o = 0, SetAlpha = function(_, a) pet:SetAlpha(a) end, IsMouseOver = function(_, ...) return pet:IsMouseOver(...) end, IsShown = function() return pet:IsShown() end }

  for _, n in ipairs({ "PartyFrame", "CompactPartyFrame", "CompactRaidFrameContainer", "PetFrame", "FocusFrame" }) do B.Cacher(_G[n]) end
  -- Les outils de raid de Blizzard (marques au sol, appel) restent : le volet revient à l'approche du bord gauche.
  local outils, oo = CompactRaidFrameManager, 0

  local e = CreateFrame("Frame")
  for _, n in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_FOCUS_CHANGED", "UNIT_PET", "PLAYER_TARGET_CHANGED", "RAID_TARGET_UPDATE", "READY_CHECK", "READY_CHECK_CONFIRM", "READY_CHECK_FINISHED" }) do e:RegisterEvent(n) end
  local PRET = { ready = { "Prêt", .5, 1, .6 }, notready = { "Pas prêt", 1, .4, .35 }, waiting = { "?", 1, .85, .4 } }
  local function pret() for _, c in ipairs(tous) do
    local t = UnitExists(c.u) and PRET[GetReadyCheckStatus(c.u) or ""]
    c.pret:SetText(t and t[1] or "")
    if t then c.pret:SetTextColor(t[2], t[3], t[4]) end
  end end
  e:SetScript("OnEvent", B.Garde("groupe", function(_, n)
    if n == "PLAYER_TARGET_CHANGED" then
      for _, c in ipairs(tous) do local m = UnitExists("target") and UnitExists(c.u) and UnitIsUnit(c.u, "target") if connu(m) then c.vise:SetShown(m) else c.vise:Hide() end end
    elseif n:find("^READY") then pret() if n == "READY_CHECK_FINISHED" then C_Timer.After(6, function() for _, c in ipairs(tous) do c.pret:SetText("") end end) end
    else for _, c in ipairs(tous) do tout(c) if n == "PLAYER_FOCUS_CHANGED" and c == focus or n == "GROUP_ROSTER_UPDATE" then for _, a in ipairs(c.auras) do a:UpdateAllAuras() end end end end
  end))
  C_Timer.NewTicker(.3, B.Garde("portée", function()
    for i = 1, 2 do if groupes[i]:IsShown() then for _, c in ipairs(groupes[i].l) do if UnitExists(c.u) then c:SetAlphaFromBoolean((UnitInRange(c.u)), 1, .45) end end end end
  end))
  e:SetScript("OnUpdate", B.Garde("affichage du groupe", function(_, dt)
    for i, k in ipairs(groupes) do
      if k:IsShown() then
        -- « Toujours visible » vaut pour le groupe et le raid ; familier et focus gardent leur effacement.
        local montre = InCombatLockdown() or B.db.groupeFixe and i <= 2 or k:IsMouseOver(60, -60, -60, 60)
        if not montre then for _, c in ipairs(k.l) do if c.blesse and UnitExists(c.u) then montre = true end end end
        k.o = B.Vers(k.o, montre and 1 or 0, dt, montre and 12 or 3)
        k:SetAlpha(k.o)
      end
    end
    if outils then oo = B.Vers(oo, outils:IsMouseOver(20, -20, -20, 60) and 1 or 0, dt, 9) outils:SetAlpha(oo) end
  end))
  for _, c in ipairs(tous) do tout(c) end
end }
