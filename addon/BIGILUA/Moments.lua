local _, B = ...
-- Annonces plein écran : zone découverte, niveau gagné, quête terminée.
B.modules[#B.modules + 1] = { "moments", function()
  local r = B.Racine("BIGILUAMoments", nil, "moments")
  local f = CreateFrame("Frame", nil, r)
  f:SetSize(1100, 260)
  f:SetPoint("TOP", 0, -190)
  f:SetFrameStrata("HIGH")
  f:Hide()
  B.Poignee("moments", "Grands titres", r, "TOP", 0, -190, 700, 200)
  local nuit = f:CreateTexture(nil, "BACKGROUND") nuit:SetTexture(B.IMG .. "lueur") nuit:SetSize(1300, 420) nuit:SetPoint("CENTER") nuit:SetVertexColor(0, 0, 0, .55)
  local halo = B.Lumiere(f, "lueur", 900, 300, B.GLACE, .3, "BACKGROUND", 1) halo:SetPoint("CENTER", 0, -10)
  local haut = B.Texte(f, 20, "CENTER") haut:SetPoint("BOTTOM", f, "CENTER", 0, 44)
  local grand = B.Texte(f, 76, "CENTER", "Light") grand:SetPoint("CENTER", 0, 0)
  local bas = B.Texte(f, 20, "CENTER") bas:SetPoint("TOP", f, "CENTER", 0, -56) bas:SetTextColor(.82, .87, .9)
  local lame = CreateFrame("Frame", nil, f) lame:SetSize(10, 3) lame:SetPoint("CENTER", 0, -46)
  local trait = B.Lumiere(lame, "trait", 10, 3, B.GLACE, 1) trait:SetAllPoints()
  local rayon = B.Lumiere(f, "rayon", 900, 330, B.GLACE, .8, "OVERLAY") rayon:SetPoint("CENTER") rayon:SetAlpha(0)
  local colonne = B.Lumiere(f, "cone", 520, 80, B.OR, 1, "BORDER") colonne:SetPoint("BOTTOM", f, "CENTER", 0, -112) colonne:SetAlpha(0)
  local ondes = {}
  for i = 1, 2 do ondes[i] = B.Lumiere(f, "orbitefuite", 120, 120, B.OR, 1, "BORDER", i) ondes[i]:SetPoint("CENTER") ondes[i]:SetAlpha(0) end
  local grains = {}
  for i = 1, 40 do grains[i] = B.Lumiere(f, "point", 12, 12, B.GLACE, 1, "OVERLAY") grains[i]:SetAlpha(0) end
  local file = {}
  local retard
  local function suivant()
    local o = table.remove(file, 1)
    -- Un combat commencé entre deux titres : la suite attend sa fin.
    while o and not o.fete and InCombatLockdown() do retard = retard or o o = table.remove(file, 1) end
    if not o then f.libre = true f:Hide() return end
    f.libre = false
    -- Sous la flèche du guide si elle est à sa place d'origine : les deux se lisent.
    local g, bas_ = B.CadreGuide(), -190
    if g and not B.db.places.moments then
      local x, y, e, m = g:GetCenter(), g:GetBottom(), g:GetEffectiveScale(), r:GetEffectiveScale()
      if x and math.abs(x * e / m - r:GetWidth() / 2) < 420 then bas_ = math.max(-420, math.min(-190, y * e / m - r:GetHeight() - 6)) end
    end
    f:SetPoint("TOP", 0, bas_)
    local c = o.c
    for _, t in ipairs({ halo, trait, rayon }) do t:SetVertexColor(c[1], c[2], c[3]) end
    haut:SetText(o.haut or "") haut:SetTextColor(c[1], c[2], c[3]) grand:SetText(o.grand) bas:SetText(o.bas or "")
    for _, g in ipairs(grains) do g.a, g.v, g.s = math.random() * 6.28, 120 + math.random() * 330, 6 + math.random() * 20 g:SetVertexColor(c[1], c[2], c[3]) g:SetSize(g.s, g.s) end
    f:SetAlpha(1) f:Show()
    -- En combat, le niveau gagné tient en une ligne courte : rien ne couvre la cible.
    local fete = o.fete and not InCombatLockdown()
    local tient = o.fete and not fete and 1 or o.tient or 2.4
    nuit:SetAlpha(o.fete and not fete and .4 or 1) f:SetScale(o.fete and not fete and .6 or 1)
    -- Niveau gagné : grand chiffre, colonne lumineuse et deux ondes.
    local k = fete and 62 or 0
    grand:SetFont((B.POLICE:gsub("Medium", "Light")), fete and 190 or 76, "")
    -- Dans WoW, le 4e argument d'une couleur remplace SetAlpha : on colore sans lui.
    colonne:SetVertexColor(c[1], c[2], c[3]) colonne:SetAlpha(0) for _, a in ipairs(ondes) do a:SetVertexColor(c[1], c[2], c[3]) a:SetAlpha(0) end
    -- Titre, trait de soulignement et faisceau.
    B.Tween(f, "m_t", 0, 1, tient + 1.3, function(_, v)
      local t = v * (tient + 1.3)
      local e, s = B.Sortie(t / .7), B.Douce((t - tient - .8) / .5)
      f:SetAlpha(math.min(1, t / .15) * (1 - s))
      grand:SetScale(1.16 - .16 * e + .03 * s) grand:SetAlpha(e)
      haut:SetAlpha(B.Sortie((t - .2) / .6)) haut:SetPoint("BOTTOM", f, "CENTER", 0, 44 + k + 14 * (1 - B.Sortie((t - .2) / .6)))
      bas:SetAlpha(B.Sortie((t - .35) / .6)) bas:SetPoint("TOP", f, "CENTER", 0, -56 - k - 14 * (1 - B.Sortie((t - .35) / .6)))
      lame:SetWidth(math.max(1, 640 * B.Sortie((t - .12) / .8) * (1 - s)))
      lame:SetPoint("CENTER", 0, -46 - k)
      halo:SetAlpha((fete and .75 or .34) * e)
      if fete then
        local m = B.Sortie(t / 1.1)
        colonne:SetSize(520, 80 + 620 * m) colonne:SetAlpha(.85 * m * (1 - .55 * B.Douce((t - .9) / 1.2)))
        for i, a in ipairs(ondes) do local q = (t - .08 - i * .16) / 1.1 local v = B.Sortie(q) a:SetSize(120 + 900 * v, 120 + 900 * v) a:SetAlpha(q > 0 and q < 1 and (1 - q) * .8 or 0) end
      end
      local p = (t - .1) / .8
      rayon:SetPoint("CENTER", -560 + 1120 * B.Douce(p), 0) rayon:SetAlpha(p > 0 and p < 1 and math.sin(p * math.pi) * .9 or 0)
      for _, g in ipairs(grains) do
        local q = fete and (t - .15) / 1.5 or 0
        g:SetAlpha(q > 0 and q < 1 and (1 - q) or 0)
        g:SetPoint("CENTER", f, "CENTER", math.cos(g.a) * g.v * 1.7 * B.Sortie(q), math.sin(g.a) * g.v * .5 * B.Sortie(q) - 60 * math.max(0, q) ^ 2)
      end
    end, 0, function(x) return math.min(1, x) end, suivant)
  end
  f.libre = true
  function B.Moment(o)
    -- Jamais en combat, sauf un niveau gagné. La dernière annonce attend la fin du combat.
    if InCombatLockdown() and not o.fete then retard = o return end
    if #file < 3 then file[#file + 1] = o end
    if f.libre then suivant() end
  end
  if B.db.momentLieu then for _, n in ipairs({ "ZoneTextFrame", "SubZoneTextFrame" }) do B.Cacher(_G[n]) end end
  local zone, sous
  local vus = {}
  local TERRITOIRE = { sanctuary = "Sanctuaire", arena = "Arène", contested = "Territoire contesté", combat = "Zone de combat", hostile = "Territoire ennemi", friendly = "Territoire allié" }
  local function territoire(partiel)
    if not C_PvP or not C_PvP.GetZonePVPInfo then return end
    local t, seul = C_PvP.GetZonePVPInfo()
    if partiel and not seul then return end
    return TERRITOIRE[t or ""]
  end
  local function lieu()
    local z = GetZoneText()
    local s = GetSubZoneText() or ""
    if not z or z == "" or z == zone and s == sous then return end
    local premiere, neuve = zone == nil, z ~= zone
    zone, sous = z, s
    if premiere or not B.db.momentLieu then return end
    if neuve then B.Moment({ grand = z, haut = s ~= "" and s ~= z and s or nil, bas = territoire(), c = B.GLACE, lieu = z .. s })
    -- Un quartier déjà annoncé il y a peu ne revient pas : passer une porte ne doit pas remplir l'écran.
    elseif s ~= "" and s ~= z and GetTime() - (vus[s] or -999) > 300 then B.Moment({ haut = z, grand = s, bas = territoire(true), c = B.GLACE, tient = 1.1, lieu = z .. s }) end
    if s ~= "" then vus[s] = GetTime() end
  end
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "QUEST_TURNED_IN" }) do e:RegisterEvent(n) end
  e:SetScript("OnEvent", B.Garde("moments", function(_, n, a, b, c)
    if n == "PLAYER_LEVEL_UP" then if B.db.momentNiveau then local n = B.SortsDuNiveau(a) B.Moment({ haut = "Niveau", grand = tostring(a), bas = n == 0 and "Niveau supérieur atteint." or n == 1 and "Un nouveau sort chez le maître de classe." or n .. " nouveaux sorts chez le maître de classe.", c = B.OR, fete = true, tient = 1.9 }) end
    elseif n == "PLAYER_REGEN_ENABLED" then local o = retard retard = nil if o then C_Timer.After(1, function() if not o.lieu or o.lieu == zone .. sous then B.Moment(o) end end) end
    elseif n == "QUEST_TURNED_IN" then
      if not B.db.momentQuete then return end
      local t = C_QuestLog.GetTitleForQuestID(a)
      B.Moment({ haut = "Quête terminée", grand = t or "", bas = (b or 0) > 0 and "+" .. BreakUpLargeNumbers(b) .. " XP" or nil, c = B.OR, tient = 1.5 })
    else C_Timer.After(.3, B.Garde("lieu", lieu)) end
  end))
end }
