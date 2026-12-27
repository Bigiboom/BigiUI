local _, B = ...
-- Éléments rattachés aux cadres Blizzard remplacés : sortie de vol ou de véhicule, totems, enchantements d'arme temporaires, humeur du familier.
B.modules[#B.modules + 1] = { "annexes", function()
  local r = B.Racine("BIGILUAAnnexes", "tailleCadres", "annexes")
  -- Au-dessus de deux rangées d'effets négatifs du joueur, durée comprise.
  local Y = 294 + B.db.cadreVieHaut + 3 * (B.db.cadreTailleDebuffs + 8)
  B.Poignee("annexes", "Totems et enchantements d'arme", r, "BOTTOMRIGHT", -430, Y, 6 * 42, 38)
  local cases = {}
  local function case(k)
    local c = cases[k]
    if c then return c end
    c = CreateFrame("Button", nil, r) c:SetSize(38, 38)
    c.c = B.Case(c, 38) c.c:SetPoint("CENTER")
    c.cd = CreateFrame("Cooldown", nil, c, "CooldownFrameTemplate") c.cd:SetAllPoints() c.cd:SetDrawEdge(false) c.cd:SetReverse(true) c.cd:SetHideCountdownNumbers(true)
    c.t = B.Texte(c, 14, "CENTER", "SemiBold") c.t:SetPoint("TOP", c, "BOTTOM", 0, -2)
    c:RegisterForClicks("RightButtonUp")
    c:SetScript("OnEnter", function() GameTooltip:SetOwner(c, "ANCHOR_TOPLEFT") if c.totem then GameTooltip:SetTotem(c.totem) else GameTooltip:SetInventoryItem("player", c.arme) end GameTooltip:Show() if c.arme and GameTooltip_HideShoppingTooltips then GameTooltip_HideShoppingTooltips(GameTooltip) end end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Clic droit : reprendre le totem, comme dans le jeu.
    c:SetScript("OnClick", function() if c.totem and not InCombatLockdown() then DestroyTotem(c.totem) end end)
    cases[k] = c
    return c
  end
  -- Quatre totems, puis la main droite et la main gauche. Chacun garde sa case tant qu'il est actif.
  local function pose() local x = 0 for k = 6, 1, -1 do local c = cases[k] if c and c:IsShown() then c:ClearAllPoints() c:SetPoint("BOTTOMRIGHT", r, "BOTTOM", -430 - x, Y) x = x + 50 end end end
  local function totems()
    for i = 1, 4 do
      local a, _, debut, duree, image = GetTotemInfo(i)
      local connu = B.Connu(a)
      local reste = GetTotemTimeLeft and GetTotemTimeLeft(i)
      -- Le jeu répond « présent » dès que l'outil est dans les sacs : sans durée, aucun totem n'est posé. En combat il cache la durée, pas le temps restant.
      if a == nil or connu and not a or B.Connu(duree) and duree <= 0 or not connu and B.Connu(reste) and (reste or 0) <= 0 then if cases[i] then cases[i]:Hide() end
      else
        local c = case(i) c.totem = i
        -- En combat le jeu peut cacher ces valeurs à l'addon : il les affiche alors lui-même.
        if connu then c.c.Met(image) c:SetAlpha(1) else c.c.i:SetTexture(image) c.c.i:SetAlpha(1) local o = GetTotemDuration and GetTotemDuration(i) if o and o.IsActive then c:SetAlphaFromBoolean(o:IsActive(), 1, 0) else c:SetAlphaFromBoolean(a, 1, 0) end end
        if B.Connu(debut) and B.Connu(duree) then if duree > 0 then c.cd:SetCooldown(debut, duree) else c.cd:Clear() end elseif GetTotemDuration and c.cd.SetCooldownFromDurationObject then local o = GetTotemDuration(i) if o then c.cd:SetCooldownFromDurationObject(o) end end
        -- SetFormattedText accepte une valeur secrète, l'addon n'a pas à la lire.
        if B.Connu(reste) and reste >= 60 then c.t:SetText(math.ceil(reste / 60) .. " min") elseif reste ~= nil then c.t:SetFormattedText("%.0f s", reste) else c.t:SetText("") end
        if B.Connu(reste) and reste < 10 then c.t:SetTextColor(1, .54, .5) else c.t:SetTextColor(.86, .91, .94) end
        c:Show()
      end
    end
  end
  local function armes()
    local main, fin, charges, _, second, fin2, charges2 = GetWeaponEnchantInfo()
    for k, x in ipairs({ { main, fin, charges, 16 }, { second, fin2, charges2, 17 } }) do
      local c = cases[4 + k]
      if not B.Connu(x[1]) or not x[1] then if c and B.Connu(x[1]) or c and x[1] == nil then c:Hide() end
      else
        c = case(4 + k) c.arme = x[4]
        c.c.Met(GetInventoryItemTexture("player", x[4]), nil, B.Connu(x[3]) and x[3] or nil)
        if B.Connu(x[2]) then
          local s = (x[2] or 0) / 1000
          c.t:SetText(s >= 60 and math.ceil(s / 60) .. " min" or s > 0 and math.ceil(s) .. " s" or "") -- sans fin annoncée : pas de « 0 s »
          -- Dernière minute en rouge.
          if s < 60 then c.t:SetTextColor(1, .54, .5) else c.t:SetTextColor(.86, .91, .94) end
        end
        c:Show()
      end
    end
  end
  local maj = B.Garde("totems et armes", function() totems() armes() pose() end)
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "PLAYER_TOTEM_UPDATE", "PLAYER_ENTERING_WORLD", "WEAPON_ENCHANT_CHANGED" }) do pcall(e.RegisterEvent, e, n) end
  e:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
  e:SetScript("OnEvent", maj)
  C_Timer.NewTicker(1, maj)

  -- Sortie de vol ou de véhicule : le bouton d'origine dépend de MainActionBar, masquée.
  local v = B.Racine("BIGILUADescendre", "tailleLames", "descendre")
  B.Poignee("descendre", "Descendre", v, "BOTTOM", 0, 300, 200, 44)
  local d
  d = B.Bouton(v, 200, 44, "Descendre", function()
    if UnitOnTaxi("player") then TaxiRequestEarlyLanding() d.t:SetText("Au prochain arrêt") d.eteint = true d.Peint() else VehicleExit() end
  end, true) d:SetPoint("BOTTOM", v, "BOTTOM", 0, 300) d:Hide()
  local function descend()
    local x = CanExitVehicle() or false
    if x and not d:IsShown() then d.t:SetText(UnitOnTaxi("player") and "Se poser au plus tôt" or "Descendre") d.eteint = false d.Peint() end
    d:SetShown(x)
  end
  local g = CreateFrame("Frame")
  for _, n in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_BONUS_ACTIONBAR", "UPDATE_VEHICLE_ACTIONBAR", "UPDATE_OVERRIDE_ACTIONBAR", "UPDATE_POSSESS_BAR", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "VEHICLE_UPDATE", "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE" }) do pcall(g.RegisterEvent, g, n) end
  g:SetScript("OnEvent", B.Garde("descendre", function() descend() C_Timer.After(.5, descend) C_Timer.After(2, descend) end))

  -- L'humeur du familier de chasseur : une pastille sur son cadre, et ce qu'il mange au survol.
  local p = BIGILUAUnite_pet
  if p and C_PetInfo and C_PetInfo.GetPetHappiness then
    local COULEURS = { { 1, .38, .32 }, { 1, .8, .36 }, { .5, .92, .56 } }
    local h = CreateFrame("Frame", nil, p) h:SetSize(24, 24) h:SetPoint("RIGHT", p, "LEFT", -6, 0) h:SetFrameLevel(p:GetFrameLevel() + 6)
    h.i = B.Image(h, "rond", 13, "OVERLAY") h.i:SetPoint("CENTER") h.l = B.Lumiere(h, "lueur", 40, 40, { 1, 1, 1 }, .5, "ARTWORK") h.l:SetPoint("CENTER") h:Hide()
    -- Texte affiché seulement si le familier est mécontent.
    h.t = B.Texte(h, 15, "RIGHT", "SemiBold") h.t:SetPoint("RIGHT", h, "LEFT", -2, 0)
    local function humeur()
      local n = C_PetInfo.GetPetHappiness()
      local _, chasseur = HasPetUI()
      local c = B.Connu(n) and chasseur and COULEURS[n]
      h:SetShown(c and true or false)
      -- L'alerte reste visible quand le cadre du familier est masqué.
      if c then h:SetParent(n < 3 and p:GetParent() or p) h:SetFrameLevel(p:GetFrameLevel() + 6) h.t:SetText(n < 3 and (n == 1 and "Mécontent, à nourrir" or "À nourrir") or "") h.t:SetTextColor(c[1], c[2], c[3]) h.n = n h.i:SetVertexColor(c[1], c[2], c[3]) h.l:SetVertexColor(c[1], c[2], c[3]) end
    end
    h:EnableMouse(true)
    h:SetScript("OnEnter", function()
      local _, degats, fidele = C_PetInfo.GetPetHappiness()
      local c = COULEURS[h.n]
      GameTooltip:SetOwner(h, "ANCHOR_TOPLEFT") GameTooltip:SetText(_G["PET_HAPPINESS" .. h.n] or "", c[1], c[2], c[3])
      if degats then GameTooltip:AddLine("Dégâts : " .. degats .. " %", .86, .91, .94) end
      if fidele and fidele ~= 0 then GameTooltip:AddLine(fidele > 0 and "Sa loyauté augmente." or "Sa loyauté baisse.", .86, .91, .94) end
      local mange = C_PetInfo.GetPetFoodTypes and C_PetInfo.GetPetFoodTypes()
      if mange and #mange > 0 then GameTooltip:AddLine("Mange : " .. table.concat(mange, ", "), .86, .91, .94, true) end
      GameTooltip:Show()
    end)
    h:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local w = CreateFrame("Frame")
    for _, n in ipairs({ "UNIT_HAPPINESS", "UNIT_PET", "PLAYER_ENTERING_WORLD" }) do pcall(w.RegisterEvent, w, n) end
    w:SetScript("OnEvent", B.Garde("humeur du familier", humeur))
  end
end }

-- Ce qui n'existe que pour une classe : points de combo (voleur, druide), mana du druide en forme animale, barre de totems (chaman), expérience du familier (chasseur).
-- Les points de combo sont gardés par la cible, comme dans le jeu d'origine : UnitPower ne les donne pas, GetComboPoints oui.
function B.PointsCombo()
  if GetComboPoints then return GetComboPoints("player", "target") end
  return UnitPower("player", Enum.PowerType.ComboPoints)
end

B.modules[#B.modules + 1] = { "ressources de classe", function()
  local _, classe = UnitClass("player")
  local Y = 146
  -- Les totems reçoivent des clics : ils restent au-dessus de la zone des lames, quelle que soit la taille choisie.
  local TOTEMS = math.max(134, math.ceil((88 + (B.db.lameHaut or 52)) * (B.db.tailleLames or 1) / math.max(.1, B.db.tailleCombo or 1)))
  if classe == "ROGUE" or classe == "DRUID" then
    local r = B.Racine("BIGILUACombo", "tailleCombo", "combo")
    B.Poignee("combo", "Points de combo", r, "BOTTOM", 0, Y - 26, 230, 38)
    -- Une barre d'état par point : le jeu remplit chacune lui-même, même quand la valeur est secrète.
    local rang = CreateFrame("Frame", nil, r) rang:SetSize(230, 12) rang:SetPoint("BOTTOM", 0, Y)
    local points = {}
    for i = 1, 5 do
      local b = B.BarreRonde(rang, i == 5 and { 1, .42, .26 } or { 1, .76, .3 }, 3)
      b:SetSize(42, 11) b:SetPoint("BOTTOM", (i - 3) * 46, 0) b:SetMinMaxValues(i - 1, i) b:SetValue(0)
      b.fond:SetAlpha(.8) B.Bord(b, 3, .72, .8, .83, .42) -- point vide : un contour discret, pas un trou noir
      points[i] = b
    end
    -- Mana du druide : la ressource affichée devient l'énergie ou la rage, le mana reste utile pour changer de forme.
    local mana
    if classe == "DRUID" then
      mana = B.BarreRonde(r, B.Teinte("mana", B.MANA), 3, 20) mana:SetSize(226, 6) mana:SetPoint("BOTTOM", 0, Y - 11) mana:SetAlpha(0)
      mana.t = B.Texte(mana, 13, "CENTER", "SemiBold") mana.t:SetPoint("TOP", mana, "BOTTOM", 0, -2)
    end
    local energie, forme = false, false
    local function maj()
      local _, t = UnitPowerType("player")
      energie, forme = t == "ENERGY", t ~= "MANA"
      local n = 0
      if UnitExists("target") then n = B.PointsCombo() end
      for _, b in ipairs(points) do b:SetValue(n) end
      if mana then
        local v, m = UnitPower("player", Enum.PowerType.Mana), UnitPowerMax("player", Enum.PowerType.Mana)
        mana:SetMinMaxValues(0, m) mana:SetValue(v, Enum.StatusBarInterpolation.ExponentialEaseOut) mana.t:SetFormattedText("%s", B.Nombre(v))
      end
    end
    local e = CreateFrame("Frame")
    for _, n in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "COMBO_TARGET_CHANGED", "UPDATE_SHAPESHIFT_FORM", "PLAYER_REGEN_DISABLED" }) do pcall(e.RegisterEvent, e, n) end
    for _, n in ipairs({ "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_DISPLAYPOWER", "UNIT_MAXPOWER" }) do e:RegisterUnitEvent(n, "player") end
    e:SetScript("OnEvent", B.Garde("points de combo", maj))
    local a, b = 0, 0
    r:SetScript("OnUpdate", B.Garde("affichage des points de combo", function(_, dt)
      local survol = rang:IsMouseOver(20, -20, -20, 20)
      local utile = InCombatLockdown() or UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDeadOrGhost("target")
      local v = B.Occupe() and 0 or B.manette and 0 or B.Vise("combo", utile and 1 or 0, survol) * B.Opacite("combo")
      a = B.Vers(a, energie and v or 0, dt, 12) rang:SetAlpha(a)
      if mana then b = B.Vers(b, forme and v or 0, dt, 12) mana:SetAlpha(b) end
    end))
    maj()
    B.Note("points de combo", "en place")
  elseif classe == "SHAMAN" and MultiCastActionBarFrame then
    -- La barre de totems du jeu est gardée telle quelle, ses boutons sont protégés. Elle est seulement placée au-dessus des lames.
    local f = MultiCastActionBarFrame
    local r = B.Racine("BIGILUATotems", "tailleCombo", "combo")
    B.Poignee("combo", "Barre de totems", r, "BOTTOM", 0, TOTEMS, 230, 38)
    local pose = f.SetPointBase or f.SetPoint
    local vide = f.ClearAllPointsBase or f.ClearAllPoints
    local function place()
      if InCombatLockdown() then return end
      if f:GetParent() ~= r then f:SetParent(r) end
      vide(f) pose(f, "BOTTOM", r, "BOTTOM", 0, TOTEMS)
    end
    local e = CreateFrame("Frame")
    for _, n in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "EDIT_MODE_LAYOUTS_UPDATED", "UPDATE_MULTI_CAST_ACTIONBAR" }) do pcall(e.RegisterEvent, e, n) end
    e:SetScript("OnEvent", B.Garde("barre de totems", function() place() C_Timer.After(.5, place) end))
    local a = 0
    r:SetScript("OnUpdate", B.Garde("affichage des totems", function(_, dt)
      local survol = f:IsShown() and f:IsMouseOver(140, -90, -40, 40)
      a = B.Vers(a, B.Occupe() and 0 or B.Vise("combo", (InCombatLockdown() or (B.ouvert or 0) > .5) and 1 or 0, survol) * B.Opacite("combo"), dt, 10) r:SetAlpha(a)
    end))
    place()
    B.Note("barre de totems", "en place")
  end
end }

-- Expérience du familier : un trait sous son cadre, le détail au survol. Seuls les chasseurs en ont une.
B.modules[#B.modules + 1] = { "expérience du familier", function()
  local p = BIGILUAUnite_pet
  local _, classe = UnitClass("player")
  if not p or classe ~= "HUNTER" or not GetPetExperience then return end
  local b = B.Barre(p, { .68, .5, .95 }) b:SetPoint("TOPLEFT", p, "BOTTOMLEFT", 8, -2) b:SetSize(152, 3) b:Hide()
  b.t = B.Texte(b, 12, "LEFT", "SemiBold") b.t:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -3)
  local function maj()
    local v, m = GetPetExperience()
    local montre = UnitExists("pet") and B.Connu(v) and B.Connu(m) and m > 0
    b:SetShown(montre and true or false)
    if not montre then return end
    b:SetMinMaxValues(0, m) b:SetValue(v, Enum.StatusBarInterpolation.ExponentialEaseOut)
    b.t:SetFormattedText("Niveau %d   %.0f %%", UnitLevel("pet"), v / m * 100)
  end
  b.t:SetAlpha(0)
  p:HookScript("OnEnter", function() b.t:SetAlpha(1) end) p:HookScript("OnLeave", function() b.t:SetAlpha(0) end)
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "PLAYER_ENTERING_WORLD", "UNIT_PET", "UNIT_PET_EXPERIENCE" }) do pcall(e.RegisterEvent, e, n) end
  e:SetScript("OnEvent", B.Garde("expérience du familier", maj))
  maj()
end }
