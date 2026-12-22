local _, B = ...

-- La minicarte n'est pas touchée : BigiTools y lit la position du joueur, au pixel près. La carte du monde reste à OpenMap.

-- Dégâts : en direct pendant le combat, bien visibles à la fin, puis effacés. Reviennent au survol.
B.modules[#B.modules + 1] = { "dégâts", function()
  local r = B.Racine("BIGILUADegats", nil, "degats")
  local f = CreateFrame("Frame", nil, r)
  f:SetSize(270, 170)
  f:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -28, 110)
  f:SetAlpha(0)
  B.Poignee("degats", "Dégâts", r, "BOTTOMRIGHT", 0, 0, 0, 0)
  B.poignees[#B.poignees].sur = f
  local titre = B.Texte(f, 14, "LEFT")
  titre:SetPoint("TOPLEFT")
  titre:SetTextColor(.86, .9, .93)
  local L = {}
  for i = 1, 5 do
    local b = B.BarreRonde(f, B.GLACE, 3, 24)
    b:SetSize(270, 5)
    b:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -18 - i * 28)
    b.n = B.Texte(b, 17, "LEFT") b.n:SetPoint("BOTTOMLEFT", b, "TOPLEFT", 0, 2)
    b.v = B.Texte(b, 17, "RIGHT") b.v:SetPoint("BOTTOMRIGHT", b, "TOPRIGHT", 0, 2)
    b:Hide()
    L[i] = b
  end
  local ok, raison = C_DamageMeter.IsDamageMeterAvailable()
  B.Note("compteur de dégâts", ok and "disponible" or "indisponible, " .. tostring(raison))
  if DamageMeter then B.Cacher(DamageMeter, true) end -- la fenêtre de Blizzard ; ses chiffres restent disponibles
  local fin = -99
  local maj = B.Garde("dégâts", function()
    local s = C_DamageMeter.GetCombatSessionFromType(Enum.DamageMeterSessionType.Current, Enum.DamageMeterType.DamageDone)
    local l = s and s.combatSources or {}
    titre:SetText(InCombatLockdown() and "Dégâts" or "Dégâts, dernier combat")
    for i, b in ipairs(L) do
      local x = l[i]
      b:SetShown(x ~= nil)
      if x then
        b:SetMinMaxValues(0, s.maxAmount)
        b:SetValue(x.totalAmount, Enum.StatusBarInterpolation.ExponentialEaseOut)
        local c = RAID_CLASS_COLORS[x.classFilename]
        if c then b:SetStatusBarColor(c.r, c.g, c.b) end
        b.n:SetText(x.name)
        b.v:SetFormattedText("%.0f", x.amountPerSecond)
        if InCombatLockdown() then B.Note("dégâts en combat", "affichés en direct") end
      end
    end
  end)
  local e = CreateFrame("Frame")
  e:RegisterEvent("PLAYER_REGEN_ENABLED")
  e:SetScript("OnEvent", function() fin = GetTime() C_Timer.After(.5, maj) end)
  C_Timer.NewTicker(.5, function() if InCombatLockdown() then maj() end end)
  local o = 0
  e:SetScript("OnUpdate", B.Garde("affichage des dégâts", function(_, dt)
    local but = (f:IsMouseOver(10, -10, -10, 10) or GetTime() - fin < 8) and 1 or InCombatLockdown() and B.db.degatsCombat and .75 or 0
    o = B.Vers(o, but, dt, 6)
    f:SetAlpha(o)
  end))
  maj()
end }
