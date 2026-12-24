local _, B = ...
-- Personnage absent (AFK) : bandeau de cinéma en bas de l'écran, personnage, heure et durée. La caméra tourne lentement.
-- Rien ne prend la souris et la minicarte reste visible.
B.modules[#B.modules + 1] = { "veille", function()
  if not UnitIsAFK then return end
  local r = B.Racine("BIGILUAVeille")
  local f = CreateFrame("Frame", nil, r) f:SetPoint("BOTTOMLEFT") f:SetPoint("BOTTOMRIGHT") f:SetHeight(230) f:SetFrameStrata("FULLSCREEN") f:SetAlpha(0) f:Hide()
  local nuit = f:CreateTexture(nil, "BACKGROUND") nuit:SetAllPoints() nuit:SetTexture(B.BLANC)
  nuit:SetGradient("VERTICAL", CreateColor(.01, .015, .025, .97), CreateColor(.01, .015, .025, 0))
  local halo = B.Lumiere(f, "lueur", 900, 420, B.GLACE, .22, "BACKGROUND", 2) halo:SetPoint("CENTER", f, "BOTTOM", -330, 60)
  local corps = CreateFrame("Frame", nil, f) corps:SetSize(1100, 230) corps:SetPoint("BOTTOM")
  local perso = B.Modele(corps, 260, 330, "player") perso:SetPoint("BOTTOMLEFT", 90, 0) perso:EnableMouse(false)
  local socle = B.Socle(corps, 240, B.GLACE) socle:SetPoint("BOTTOMLEFT", 100, 2) socle:SetFrameLevel(math.max(0, perso:GetFrameLevel() - 1))
  local nom = B.Texte(corps, 58, "LEFT", "Light") nom:SetPoint("BOTTOMLEFT", 370, 84)
  local sous = B.Texte(corps, 20, "LEFT") sous:SetPoint("BOTTOMLEFT", 374, 56) sous:SetTextColor(.82, .88, .91)
  local depuis = B.Texte(corps, 18, "LEFT", "SemiBold") depuis:SetPoint("BOTTOMLEFT", 374, 28) depuis:SetTextColor(B.GLACE[1], B.GLACE[2], B.GLACE[3])
  local heure = B.Texte(corps, 58, "RIGHT", "Light") heure:SetPoint("BOTTOMRIGHT", -40, 84)
  local jour = B.Texte(corps, 20, "RIGHT") jour:SetPoint("BOTTOMRIGHT", -42, 56) jour:SetTextColor(.82, .88, .91)
  local JOURS = { "Dimanche", "Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi" }
  local debut, tourne, actif, absent
  local function temps()
    local s = math.floor(GetTime() - debut)
    depuis:SetText(s < 60 and "Absent depuis moins d'une minute" or s < 3600 and "Absent depuis " .. math.floor(s / 60) .. " min" or ("Absent depuis %d h %02d"):format(math.floor(s / 3600), math.floor(s / 60) % 60))
    heure:SetText(date("%H:%M")) jour:SetText(JOURS[tonumber(date("%w")) + 1] .. " " .. date("%d/%m"))
  end
  local function camera(v)
    if v and B.db.veilleCamera and B.db.anims and MoveViewLeftStart and not tourne then tourne = true MoveViewLeftStart(.02)
    elseif not v and tourne then tourne = false if MoveViewLeftStop then MoveViewLeftStop() end end
  end
  local function va(v)
    if v == (actif or false) then return end
    actif = v
    B.absent = v
    camera(v)
    if v then
      local classe, code = UnitClass("player")
      local guilde = GetGuildInfo and GetGuildInfo("player")
      nom:SetText(B.NomComplet()) nom:SetTextColor(B.Classe(code))
      sous:SetText("Niveau " .. UnitLevel("player") .. "   " .. (classe or "") .. (B.Connu(guilde) and guilde ~= "" and "   <" .. guilde .. ">" or ""))
      temps() perso.Montre() GameTooltip:Hide() f:Show() socle.Nait()
    end
    B.Tween(f, "m_v", f.m_v or 0, v and 1 or 0, v and 1.2 or .3, function(_, x) f:SetAlpha(x) corps:SetPoint("BOTTOM", 0, -40 * (1 - x)) end, 0, B.Douce, function() if not actif then f:Hide() end end)
  end
  -- Une fenêtre ouverte passe avant : l'écran d'absence revient quand elle se ferme.
  -- La souris bouge : le joueur est revenu, même si le jeu le dit encore absent. L'écran revient après trente secondes sans mouvement.
  local sx, sy, bouge = nil, nil, -99
  local function juge()
    local x, y = GetCursorPosition()
    if B.Connu(x) and B.Connu(y) then
      if absent and sx and math.abs(x - sx) + math.abs(y - sy) > 4 then bouge = GetTime() end
      sx, sy = x, y
    end
    local libre = GetTime() - bouge > 30 and not (BIGILUAFenetre and BIGILUAFenetre:IsShown())
    for _, w in pairs(B.fenetres) do if w.temoin:IsShown() then libre = false end end
    -- Les fenêtres du jeu aussi (hôtel des ventes, aide). Celles que nos écrans remplacent restent ouvertes, invisibles.
    if GetUIPanel then for _, k in ipairs({ "left", "center", "right", "doublewide", "fullscreen" }) do local w = GetUIPanel(k) if w and w:IsShown() and (w:GetEffectiveAlpha() or 1) > .01 then libre = false end end end
    va(absent and libre or false)
  end
  C_Timer.NewTicker(.25, B.Garde("veille", function() if absent or actif then juge() end if actif then temps() end end))
  local e = CreateFrame("Frame")
  e:RegisterUnitEvent("PLAYER_FLAGS_CHANGED", "player")
  for _, n in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD" }) do e:RegisterEvent(n) end
  e:SetScript("OnEvent", B.Garde("veille", function(_, n)
    local v = UnitIsAFK("player")
    -- Une valeur cachée par le jeu compte comme une présence : l'écran ne reste jamais bloqué.
    local avant = absent
    absent = n ~= "PLAYER_LEAVING_WORLD" and n ~= "PLAYER_REGEN_DISABLED" and not InCombatLockdown() and B.Connu(v) and v and true or false
    if absent and not avant then debut, bouge, sx = GetTime(), -99, nil end
    juge()
    -- Juste après un chargement, le jeu n'a pas encore le personnage à montrer.
    if n == "PLAYER_ENTERING_WORLD" and absent then C_Timer.After(2, function() if actif then perso.Montre() end end) end
  end))
end }
