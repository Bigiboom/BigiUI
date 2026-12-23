local _, B = ...
-- Postures sous le cadre du joueur, familier à droite, points de combo au-dessus des barres. Leur affichage suit celui des barres.
local T, PAS = 30, 33
local function rangee(r, n, x, relais, infobulle)
  local l = {}
  for i = 1, n do
    local d = _G[relais .. i]
    if d then
      local b = CreateFrame("Button", "BIGILUA" .. relais .. i, r, "SecureActionButtonTemplate")
      b:SetSize(T, T)
      b:SetPoint("BOTTOMLEFT", r, "BOTTOM", x + (i - 1) * PAS, 70)
      b:RegisterForClicks("AnyUp")
      b:SetAttribute("useOnKeyDown", false)
      b:SetAttribute("type", "click")
      b:SetAttribute("clickbutton", d)
      B.Carte(b, 6, 0, 0, 0, .55)
      B.Bord(b, 6, 1, 1, 1, .14)
      b.i = b:CreateTexture(nil, "ARTWORK")
      b.i:SetPoint("TOPLEFT", 1, -1)
      b.i:SetPoint("BOTTOMRIGHT", -1, 1)
      b.i:SetTexCoord(.08, .92, .08, .92)
      B.Masque(b, true, b.i)
      b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
      b.cd:SetAllPoints(b.i)
      b.cd:SetDrawEdge(false)
      b.actif = b:CreateTexture(nil, "OVERLAY")
      b.actif:SetColorTexture(B.GLACE[1], B.GLACE[2], B.GLACE[3], 1)
      b.actif:SetPoint("TOP", b, "BOTTOM", 0, -1)
      b.actif:SetSize(T, 2)
      b:SetScript("OnEnter", function(s) GameTooltip:SetOwner(s, "ANCHOR_TOPRIGHT") infobulle(i) end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      l[#l + 1] = b
    end
  end
  return l
end
local function froid(b, debut, duree)
  if B.Connu(debut) and B.Connu(duree) and duree > 0 then b.cd:SetCooldown(debut, duree) else b.cd:Clear() end
end

B.modules[#B.modules + 1] = { "postures et familier", function()
  local r = B.Racine("BIGILUAPostures", "tailleLames", "postures")
  local q = B.Racine("BIGILUAFamilierBarre", "tailleLames", "barreFamilier")
  B.Poignee("postures", "Postures", r, "BOTTOMLEFT", -510, 70, 6 * PAS, T)
  B.Poignee("barreFamilier", "Ordres du familier", q, "BOTTOMLEFT", 380, 70, 10 * PAS, T)
  local postures = rangee(r, 10, -510, "StanceButton", function(i) GameTooltip:SetShapeshift(i) end)
  local ordres = rangee(q, 10, 380, "PetActionButton", function(i) GameTooltip:SetPetAction(i) end)
  -- Les lames prennent la place dont elles ont besoin : postures et ordres se rangent de chaque côté.
  local pr, pq = B.poignees[#B.poignees - 1], B.poignees[#B.poignees]
  function B.CalePostures()
    if InCombatLockdown() then return end
    local d = B.demiLames or 0
    pr.x, pq.x = -math.max(510, d + 14 + 6 * PAS), math.max(380, d + 14)
    -- Au-delà d'une vingtaine de lames, deux rangées : sinon les derniers ordres sortiraient de l'écran.
    local deux = d > 480
    local np, no = deux and 3 or 10, deux and 5 or 10
    if deux then pr.x = -(d + 14 + np * PAS) end
    pr.l, pr.h, pq.l, pq.h = (deux and 3 or 6) * PAS, deux and T + PAS or T, no * PAS, deux and T + PAS or T
    for i, b in ipairs(postures) do b:SetPoint("BOTTOMLEFT", r, "BOTTOM", pr.x + (i - 1) % np * PAS, 70 + math.floor((i - 1) / np) * PAS) end
    for i, b in ipairs(ordres) do b:SetPoint("BOTTOMLEFT", q, "BOTTOM", pq.x + (i - 1) % no * PAS, 70 + math.floor((i - 1) / no) * PAS) end
    if B.CaleCompteur then B.CaleCompteur() end
  end
  B.CalePostures()
  B.Effacer(PetActionBar)
  for i = 1, 10 do local b = _G["PetActionButton" .. i] if b then b:EnableMouse(false) end end
  RegisterStateDriver(q, "visibility", "[pet]show;hide")
  local function maj()
    local n = GetNumShapeshiftForms()
    for i, b in ipairs(postures) do
      if not InCombatLockdown() then b:SetShown(i <= n) end
      if i <= n then
        local image, actif, possible = GetShapeshiftFormInfo(i)
        b.i:SetTexture(image)
        b.i:SetDesaturated(not possible)
        b.actif:SetShown(actif and true or false)
        froid(b, GetShapeshiftFormCooldown(i))
      end
    end
    for i, b in ipairs(ordres) do
      local nom, image, jeton, actif, _, auto = GetPetActionInfo(i)
      b:SetAlpha(nom and 1 or 0)
      b.i:SetTexture(jeton and _G[image] or image)
      b.actif:SetShown(nom and (actif or auto) and true or false)
      if auto then b.actif:SetColorTexture(1, .8, .3, 1) else b.actif:SetColorTexture(B.GLACE[1], B.GLACE[2], B.GLACE[3], 1) end
      if nom then froid(b, GetPetActionCooldown(i)) end
    end
  end
  -- Points de combo : une barre d'état par point, compatible avec une valeur secrète.
  local COMBO = Enum.PowerType.ComboPoints
  local c = B.Racine("BIGILUACombo", "tailleLames", "lames")
  local traits, combo = {}, false
  for i = 1, 5 do
    local b = B.BarreRonde(c, { 1, .72, .3 }, 3)
    b:SetSize(36, 5)
    b:SetPoint("BOTTOM", c, "BOTTOM", (i - 3) * 41, 152)
    b:SetMinMaxValues(i - 1, i)
    b:SetValue(0)
    traits[i] = b
  end
  local function points()
    local _, t = UnitPowerType("player")
    local m = UnitPowerMax("player", COMBO)
    combo = t == "ENERGY" and (issecretvalue(m) or m > 0)
    if combo then for _, b in ipairs(traits) do b:SetValue(UnitPower("player", COMBO)) end end
  end
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "UPDATE_SHAPESHIFT_FORM", "UPDATE_SHAPESHIFT_FORMS", "UPDATE_SHAPESHIFT_USABLE", "UPDATE_SHAPESHIFT_COOLDOWN", "PET_BAR_UPDATE", "PET_BAR_UPDATE_COOLDOWN", "UNIT_PET", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED" }) do e:RegisterEvent(n) end
  for _, n in ipairs({ "UNIT_POWER_UPDATE", "UNIT_DISPLAYPOWER", "UNIT_MAXPOWER" }) do e:RegisterUnitEvent(n, "player") end
  e:SetScript("OnEvent", B.Garde("postures et familier", function(_, n) if not n:find("POWER") then maj() end points() end))
  local a, b = 0, 0
  e:SetScript("OnUpdate", B.Garde("affichage des postures", function(_, dt)
    a = B.Vers(a, B.Vise("postures", InCombatLockdown() and 1 or 0, #postures > 0 and postures[1]:IsMouseOver(60, -60, -80, 260)), dt, 8)
    b = B.Vers(b, B.Vise("postures", InCombatLockdown() and 1 or 0, #ordres > 0 and ordres[1]:IsMouseOver(60, -60, -80, 360)), dt, 8)
    r:SetAlpha(a) q:SetAlpha(b) c:SetAlpha(combo and (B.ouvert or 0) or 0)
  end))
  maj() points()
end }
