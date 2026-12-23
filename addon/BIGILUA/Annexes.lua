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
    c.cd = CreateFrame("Cooldown", nil, c, "CooldownFrameTemplate") c.cd:SetAllPoints() c.cd:SetDrawEdge(false) c.cd:SetReverse(true)
    c.t = B.Texte(c, 14, "CENTER", "SemiBold") c.t:SetPoint("TOP", c, "BOTTOM", 0, -2)
    c:RegisterForClicks("RightButtonUp")
    c:SetScript("OnEnter", function() GameTooltip:SetOwner(c, "ANCHOR_TOPLEFT") if c.totem then GameTooltip:SetTotem(c.totem) else GameTooltip:SetInventoryItem("player", c.arme) end GameTooltip:Show() end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Clic droit : reprendre le totem, comme dans le jeu.
    c:SetScript("OnClick", function() if c.totem and not InCombatLockdown() then DestroyTotem(c.totem) end end)
    cases[k] = c
    return c
  end
  -- Quatre totems, puis la main droite et la main gauche. Chacun garde sa case tant qu'il est actif.
  local function pose() local x = 0 for k = 6, 1, -1 do local c = cases[k] if c and c:IsShown() then c:ClearAllPoints() c:SetPoint("BOTTOMRIGHT", r, "BOTTOM", -430 - x, Y) x = x + 42 end end end
  local function totems()
    for i = 1, 4 do
      local a, _, debut, duree, image = GetTotemInfo(i)
      local connu = B.Connu(a)
      if a == nil or connu and not a then if cases[i] then cases[i]:Hide() end
      else
        local c = case(i) c.totem = i
        -- En combat le jeu peut cacher ces valeurs à l'addon : il les affiche alors lui-même.
        if connu then c.c.Met(image) c:SetAlpha(1) else c.c.i:SetTexture(image) c.c.i:SetAlpha(1) c:SetAlphaFromBoolean(a, 1, 0) end
        if B.Connu(debut) and B.Connu(duree) then if duree > 0 then c.cd:SetCooldown(debut, duree) else c.cd:Clear() end elseif GetTotemDuration and c.cd.SetCooldownFromDurationObject then local o = GetTotemDuration(i) if o then c.cd:SetCooldownFromDurationObject(o) end end
        -- SetFormattedText accepte une valeur secrète, l'addon n'a pas à la lire.
        local reste = GetTotemTimeLeft and GetTotemTimeLeft(i)
        if reste ~= nil then c.t:SetFormattedText("%.0f s", reste) else c.t:SetText("") end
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
          c.t:SetText(s >= 60 and math.ceil(s / 60) .. " min" or math.ceil(s) .. " s")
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
