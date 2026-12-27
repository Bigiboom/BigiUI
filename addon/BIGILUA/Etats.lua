local _, B = ...
-- États du personnage que le jeu montre à part : souffle et fatigue, perte de contrôle, rythme des coups, usure de l'équipement.
local function module(nom, f) B.modules[#B.modules + 1] = { nom, f } end
local function ecoute(l, nom, f)
  local e = CreateFrame("Frame")
  for _, n in ipairs(l) do pcall(e.RegisterEvent, e, n) end
  e:SetScript("OnEvent", B.Garde(nom, f))
  return e
end
local function duree(s) s = math.ceil(math.max(0, s)) return s >= 60 and ("%d:%02d"):format(math.floor(s / 60), s % 60) or s .. " s" end

-- Souffle, fatigue, feinte : une barre fine par minuteur, en haut de l'écran comme dans le jeu.
module("jauges", function()
  if not GetMirrorTimerProgress then return end
  local r = B.Racine("BIGILUAJauges", nil, "jauges")
  B.Poignee("jauges", "Souffle et fatigue", r, "TOP", 0, -190, 236, 34)
  local TEINTES = { BREATH = { .3, .68, .95 }, EXHAUSTION = { .95, .66, .25 }, FEIGNDEATH = { .68, .52, .95 }, DEATH = { .9, .32, .3 } }
  local lignes = {}
  for i = 1, 3 do
    local f = CreateFrame("Frame", nil, r) f:SetSize(236, 34) f:SetPoint("TOP", 0, -190 - (i - 1) * 40) f:Hide()
    B.Fond(f, .5)
    f.b = B.BarreRonde(f, B.GLACE, 3, 24) f.b:SetPoint("BOTTOM") f.b:SetSize(236, 9)
    f.t = B.Texte(f, 16, "LEFT") f.t:SetPoint("BOTTOMLEFT", f.b, "TOPLEFT", 2, 3)
    f.d = B.Texte(f, 17, "RIGHT", "SemiBold") f.d:SetPoint("BOTTOMRIGHT", f.b, "TOPRIGHT", -2, 2)
    lignes[i] = f
  end
  -- Un guide affiché en haut de l'écran : les barres passent dessous, comme les avis. Une place choisie à la main reste.
  local bas = 0
  local function place()
    local b = not B.db.places.jauges and B.SousGuide and B.SousGuide(r) or 0
    if math.abs(b - bas) < 2 then return end
    bas = b
    for i, f in ipairs(lignes) do f:SetPoint("TOP", 0, -190 - bas - (i - 1) * 40) end
  end
  local function ligne(timer, neuve)
    local libre
    for _, f in ipairs(lignes) do if f.timer == timer then return f end if not f.timer then libre = libre or f end end
    return neuve and libre or nil
  end
  local function peint(f, v)
    v = math.max(0, v / 1000)
    local baisse = f.avant and v < f.avant
    f.avant = v
    f.b:SetValue(v) f.d:SetText(duree(v))
    -- Dernier quart : rouge, seulement si le temps diminue. Remonter à la surface ne doit pas alarmer.
    local c = baisse and v < f.max_ * .25 and TEINTES.DEATH or TEINTES[f.timer] or B.GLACE
    if c ~= f.c then f.c = c f.b:SetStatusBarColor(c[1], c[2], c[3]) end
  end
  local function lance(timer, v, m, fige, nom)
    if not timer or timer == "UNKNOWN" or not B.Connu(v) or not B.Connu(m) or m <= 0 then return end
    local f = ligne(timer, true)
    if not f then return end
    f.timer, f.max_, f.fige, f.avant, f.c = timer, m / 1000, fige and fige ~= 0, nil, nil
    f.b:SetMinMaxValues(0, m / 1000) f.t:SetText(nom or "")
    peint(f, v) place()
    if not f:IsShown() then f:Show() B.Tween(f, "m_a", 0, 1, .25, function(_, a) f:SetAlpha(a) end) end
  end
  for _, f in ipairs(lignes) do f:SetScript("OnUpdate", function() if f.timer and not f.fige then local v = GetMirrorTimerProgress(f.timer) if B.Connu(v) then peint(f, v) end end end) end
  local tic = 0
  lignes[1]:HookScript("OnUpdate", function(_, dt) tic = tic + dt if tic > .5 then tic = 0 place() end end)
  B.Cacher(MirrorTimerContainer)
  ecoute({ "PLAYER_ENTERING_WORLD", "MIRROR_TIMER_START", "MIRROR_TIMER_STOP", "MIRROR_TIMER_PAUSE" }, "souffle", function(_, n, timer, a, b, _, c, d)
    if n == "PLAYER_ENTERING_WORLD" then
      for _, f in ipairs(lignes) do f.timer = nil f:Hide() end
      for i = 1, 3 do local t, v, m, _, fige, nom = GetMirrorTimerInfo(i) lance(t, v, m, fige, nom) end
    elseif n == "MIRROR_TIMER_START" then lance(timer, a, b, c, d)
    else
      local f = ligne(timer)
      if not f then return end
      if n == "MIRROR_TIMER_STOP" then f.timer = nil f:Hide() else f.fige = a and a ~= 0 end
    end
  end)
  B.Note("jauges", "en place")
end)

-- Étourdi, apeuré, réduit au silence : l'effet, son icône et le temps restant, au-dessus du personnage.
module("contrôle", function()
  if not C_LossOfControl or not LossOfControlFrame then return end
  local r = B.Racine("BIGILUAControle", "tailleCadres", "controle")
  B.Poignee("controle", "Perte de contrôle", r, "CENTER", 0, 6, 290, 64)
  local f = CreateFrame("Frame", nil, r) f:SetSize(290, 64) f:SetPoint("CENTER", 0, 6) f:SetFrameStrata("DIALOG") f:Hide()
  B.Fond(f, .62)
  f.i = B.Case(f, 56) f.i:SetPoint("LEFT") f.i.Met(nil)
  f.t = B.Texte(f, 24, "LEFT", "SemiBold") f.t:SetPoint("TOPLEFT", f, "TOPLEFT", 70, -5) f.t:SetWidth(220) f.t:SetWordWrap(false) f.t:SetTextColor(1, .62, .55)
  f.b = B.BarreRonde(f, { .95, .38, .33 }, 3, 24) f.b:SetPoint("BOTTOMLEFT", 70, 6) f.b:SetSize(170, 9)
  f.d = B.Texte(f, 17, "RIGHT", "SemiBold") f.d:SetPoint("LEFT", f.b, "RIGHT", 8, 0)
  local temps = C_DurationUtil.CreateDurationTextBinding()
  local forme = C_StringUtil.CreateSecondsFormatter() forme:SetDefaultAbbreviation(Enum.SecondsFormatterAbbreviation.OneLetter) forme:SetMillisecondsThreshold(60)
  temps:SetFormatter(forme) temps:SetFontString(f.d) temps:SetEnabled(true)
  local ENTIER, BREF = 2, 1
  local fin
  local function montre(d, index, entre)
    -- Alerte coupée dans les options du jeu : elle le reste ici.
    if C_CVar.GetCVar("lossOfControl") == "0" then f:Hide() return end
    -- En combat le jeu peut cacher le nom, l'icône et la durée : ils sont affichés sans être lus.
    local nom = d.displayText
    if B.Connu(d.locType) and d.locType == "SCHOOL_INTERRUPT" and B.Connu(d.lockoutSchool) and d.lockoutSchool ~= 0 and LOSS_OF_CONTROL_DISPLAY_INTERRUPT_SCHOOL then
      nom = LOSS_OF_CONTROL_DISPLAY_INTERRUPT_SCHOOL:format(C_Spell.GetSchoolString(d.lockoutSchool))
    end
    f.t:SetText(nom) f.i.i:SetTexture(d.iconTexture) f.i.i:SetAlpha(1)
    local o = d.displayType == ENTIER and C_LossOfControl.GetActiveLossOfControlDuration("player", index) or nil
    f.b:SetShown(o ~= nil) f.d:SetShown(o ~= nil)
    if o then f.b:SetTimerDuration(o, Enum.StatusBarInterpolation.Immediate, Enum.StatusBarTimerDirection.RemainingTime) temps:SetDuration(o) end
    f.rang_, f.genre_ = d.priority, d.displayType
    fin = d.displayType == BREF and GetTime() + 1.5 or nil
    if entre or not f:IsShown() then
      f:Show()
      B.Tween(f, "m_e", 0, 1, .3, function(_, v) f:SetAlpha(math.min(1, v * 2)) f:SetScale(1.18 - .18 * v) end, 0, B.Sortie)
      if SOUNDKIT and SOUNDKIT.UI_LOSS_OF_CONTROL_START then PlaySound(SOUNDKIT.UI_LOSS_OF_CONTROL_START) end
    end
  end
  local function actuel(entre)
    local d = C_LossOfControl.GetActiveLossOfControlData(1)
    if d and d.displayType == ENTIER then montre(d, 1, entre) elseif not fin then f:Hide() end
  end
  -- Le jeu est aussi interrogé cinq fois par seconde : l'alerte part même si la fin de l'effet n'est pas annoncée.
  local tour = 0
  f:SetScript("OnUpdate", B.Garde("fin de perte de contrôle", function(_, dt)
    tour = tour + dt
    if fin and GetTime() > fin then fin = nil actuel() elseif not fin and tour > .2 then tour = 0 if not C_LossOfControl.GetActiveLossOfControlData(1) then f:Hide() end end
  end))
  B.Cacher(LossOfControlFrame)
  local e = ecoute({ "PLAYER_ENTERING_WORLD" }, "perte de contrôle", function(_, n, _, index)
    if n == "LOSS_OF_CONTROL_ADDED" then
      local d = C_LossOfControl.GetActiveLossOfControlData(index)
      if not d then return end
      -- Une alerte brève ne remplace jamais un effet plus important déjà affiché.
      if d.displayType == BREF then if not f:IsShown() or d.priority > (f.rang_ or 0) then montre(d, index, true) end
      elseif index == 1 then fin = nil actuel(true) end
    else if n == "PLAYER_ENTERING_WORLD" then fin = nil end if not fin then actuel() end end
  end)
  e:RegisterUnitEvent("LOSS_OF_CONTROL_ADDED", "player") e:RegisterUnitEvent("LOSS_OF_CONTROL_UPDATE", "player")
  B.Note("contrôle", "en place")
end)

-- Rythme des coups : un trait par arme sous la barre d'incantation, visible seulement quand le personnage frappe.
module("rythme", function()
  if not C_SwingTimer then return end
  local y = 254
  for _, p in ipairs(B.poignees) do if p.place == "incantation" then y = p.y end end
  -- Même place que l'incantation : les deux se déplacent ensemble.
  local r = B.Racine("BIGILUARythme", "tailleCadres", "incantation")
  local GAUCHE = Enum.PlayerSwingType.OffHand
  local traits = {}
  for i = 1, 2 do
    local b = B.BarreRonde(r, i == 1 and { .93, .88, .78 } or { .68, .72, .78 }, 2, 14)
    b:SetSize(276, 3) b:SetPoint("BOTTOM", r, "BOTTOM", 0, y - 2 - i * 4) b:SetAlpha(0) b:Hide()
    b:SetScript("OnUpdate", B.Garde("rythme", function(_, dt)
      local v = (GetTime() - b.debut) / b.temps_
      b:SetValue(math.min(1, v))
      -- Aucun nouveau coup : le trait s'efface.
      local but = v < 1.25 and B.Opacite("incantation") or 0
      b.o = B.Vers(b.o or 0, but, dt, 12) b:SetAlpha(b.o)
      if but == 0 and b.o < .02 then b.o = 0 b:Hide() end
    end))
    traits[i] = b
  end
  for _, n in ipairs({ "SwingTimerManagerFrame", "SwingTimerMainHandFrame", "SwingTimerOffHandFrame", "SwingTimerRangedFrame" }) do B.Cacher(_G[n]) end
  ecoute({ "PLAYER_SWING" }, "rythme des coups", function(_, _, temps, arme)
    if not B.Connu(temps) or not B.Connu(arme) or temps <= 0 then return end
    local b = traits[arme == GAUCHE and 2 or 1]
    b.debut, b.temps_ = GetTime(), temps
    b:SetValue(0) b:Show()
  end)
  B.Note("rythme", "en place")
end)

-- Usure : une ligne au-dessus du menu, seulement quand une pièce approche de la casse.
module("usure", function()
  local r = B.Racine("BIGILUAUsure", "tailleMenu", "usure")
  B.Poignee("usure", "Usure de l'équipement", r, "BOTTOMRIGHT", -24, 62, 210, 26)
  local f = CreateFrame("Button", nil, r) f:SetSize(210, 26) f:SetPoint("BOTTOMRIGHT", -24, 62) f:Hide()
  B.Fond(f, .5)
  f.t = B.Texte(f, 16, "RIGHT") f.t:SetPoint("RIGHT", -2, 0)
  local pieces = {}
  local function maj()
    pieces = {}
    local pire, casse = 1, 0
    for i = 1, 18 do
      local d, m = GetInventoryItemDurability(i)
      if B.Connu(d) and B.Connu(m) and m > 0 then
        local v = d / m
        if v < 1 then pieces[#pieces + 1] = { i = i, v = v } end
        if d == 0 then casse = casse + 1 end
        pire = math.min(pire, v)
      end
    end
    table.sort(pieces, function(a, b) if a.v ~= b.v then return a.v < b.v end return a.i < b.i end)
    local montre = casse > 0 or pire * 100 < B.db.usureSeuil
    f:SetShown(montre)
    if not montre then return end
    if casse > 0 then f.t:SetText(casse == 1 and "Une pièce est cassée" or casse .. " pièces sont cassées") f.t:SetTextColor(1, .45, .4)
    else f.t:SetFormattedText("Durabilité : %d %%", math.floor(pire * 100)) f.t:SetTextColor(1, .8, .42) end
    f:SetWidth(f.t:GetStringWidth() + 8)
  end
  B.UsureMaj = B.Garde("usure", maj)
  f:SetScript("OnEnter", function()
    GameTooltip:SetOwner(f, "ANCHOR_TOPLEFT") GameTooltip:SetText("Équipement abîmé", 1, 1, 1)
    for k, p in ipairs(pieces) do
      if k > 8 then break end
      GameTooltip:AddDoubleLine(GetInventoryItemLink("player", p.i) or "Pièce " .. p.i, math.floor(p.v * 100) .. " %", 1, 1, 1, 1, p.v < .2 and .5 or .85, p.v < .2 and .45 or .5)
    end
    GameTooltip:AddLine("Un marchand qui répare remet tout à neuf.", .74, .81, .85, true) GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f:SetScript("OnUpdate", function(_, dt) f.o = B.Vers(f.o or 0, (B.menuVise or B.Occupe()) and 0 or InCombatLockdown() and .45 or 1, dt, B.menuVise and 24 or 12) f:SetAlpha(f.o) end)
  B.Cacher(DurabilityFrame)
  ecoute({ "PLAYER_ENTERING_WORLD", "UPDATE_INVENTORY_DURABILITY", "UPDATE_INVENTORY_ALERTS", "PLAYER_EQUIPMENT_CHANGED" }, "usure de l'équipement", maj)
  B.Note("usure", "en place")
end)
