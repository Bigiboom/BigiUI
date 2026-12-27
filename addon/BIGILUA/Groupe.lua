local _, B = ...
-- Groupe, raid, focus, familier : le même petit cadre partout, cliquable en combat.
local connu = B.Connu
local tous = {}

-- Vie manquante : presque noire, pour que la vie restante se lise d'un coup d'œil.
local MANQUE, GRIS = { .13, .035, .045 }, { .4, .52, .6 }
B.MANQUE = MANQUE
local function vie(c)
  local u = c.u
  local v, m = B.Sante(u)
  B.Vie(c.vie, v, m, u)
  c.soin:SetMinMaxValues(0, m)
  local soins = UnitGetIncomingHeals(u)
  if not B.Rendu(soins) then soins = 0 end -- peut être secret : jamais testé avec « or »
  c.soin:SetValue(soins)
  c.blesse = B.Blesse(v, m)
  local etat = not UnitIsConnected(u) and "Déconnecté" or UnitIsDeadOrGhost(u) and "Mort"
  B.MajBouclier(c, u, etat)
  c.vie:SetAlpha(etat and 0 or 1)
  c.soin:SetAlpha(etat and 0 or .5)
  local q = B.Teinte("manque", MANQUE)
  c.fond:SetVertexColor(etat and .08 or q[1], etat and .09 or q[2], etat and .1 or q[3], .88)
  if c.energie then c.energie:SetAlpha(etat and 0 or 1) end
  for _, a in ipairs(c.auras) do a:SetAlpha(etat and 0 or 1) end
  c.alerte:SetAlpha(etat and 0 or B.Part(u, B.CRITIQUE, 0))
  local g = B.db.groupePct
  c.pct:SetAlpha((etat or g == "toujours") and 1 or g == "jamais" and 0 or B.Part(u, B.ENTAME, 0))
  if etat then c.pct:SetText(etat) else B.EcritPart(c.pct, "%.0f %%", u) end
end
local function energie(c)
  if not c.energie then return end
  local v, m = UnitPower(c.u), UnitPowerMax(c.u)
  if not B.Rendu(v) or not B.Rendu(m) then v, m = 0, 1 end
  c.energie:SetMinMaxValues(0, m)
  c.energie:SetValue(v, c.saute and Enum.StatusBarInterpolation.Immediate or Enum.StatusBarInterpolation.ExponentialEaseOut)
end
local function identite(c)
  local u = c.u
  local r, g, b = B.Couleur(u)
  -- Toute la barre porte la couleur de la classe ; les classes très claires sont assombries pour garder le nom lisible.
  local k = .86 - .2 * math.max(0, (r + g + b) / 3 - .5) * 2
  if B.db.groupeClasse then c.vie:SetStatusBarColor(r * k, g * k, b * k) else c.vie:SetStatusBarColor(B.Ton(GRIS[1], GRIS[2], GRIS[3])) end
  c.nom:SetTextColor(1, 1, 1)
  c.nom:SetText(B.NomComplet(u))
  if c.energie then
    local _, t = UnitPowerType(u)
    local p = connu(t) and PowerBarColor[t]
    if t == "MANA" or not p then c.energie:SetStatusBarColor(.2, .42, .74) else c.energie:SetStatusBarColor(p.r * .9, p.g * .9, p.b * .9) end
  end
  B.Marque(c.marque, u)
  local s = ""
  local chef, jcj = UnitIsGroupLeader(u), UnitIsPVP(u)
  if connu(chef) and chef then s = "|cffffd98aChef|r" end
  if connu(jcj) and jcj then s = s .. (s ~= "" and "  " or "") .. "|cffff8a7aJcJ|r" end
  c.chef:SetText(s)
end
local function tout(c)
  if not UnitExists(c.u) then return end
  identite(c) vie(c) energie(c)
  if not c.portrait.absent then c.portrait.Maj() end
  if c.sort then B.Incante(c) end
end

local PL = 48 -- largeur du portrait, à gauche de la barre
local PR = 36 -- en raid : dans la case, à droite de la vie
local function unite(parent, u, l, h, petit, sans)
  local PR = sans and petit and 0 or PR
  local c = CreateFrame("Button", "BIGILUAUnite_" .. u, parent, "SecureUnitButtonTemplate")
  c.u, c.unite, c.auras = u, u, {}
  c:SetSize(l, h)
  c:RegisterForClicks("AnyUp")
  c:SetAttribute("unit", u)
  c:SetAttribute("type1", "target")
  c:SetAttribute("type2", "togglemenu")
  c.fond = B.Lamelle(c, MANQUE[1], MANQUE[2], MANQUE[3], .88)
  if petit then
    c.portrait = B.Portrait(c, u, PR, h, { sens = -1, raid = true })
    c.portrait:SetPoint("RIGHT")
    c.portrait:SetFrameLevel(c:GetFrameLevel() + 2)
  else
    c.portrait = B.Portrait(c, u, PL, h + 12, { sens = 1 })
    c.portrait:SetPoint("BOTTOMRIGHT", c, "BOTTOMLEFT", -5, 0)
    c:SetHitRectInsets(-PL - 5, 0, 0, 0)
  end
  if sans then c.portrait:Hide() c.portrait:SetScript("OnShow", function(s) s:Hide() end) c.portrait.absent = true if not petit then c:SetHitRectInsets(0, 0, 0, 0) end end
  local e = petit and 3 or 7
  local lv = petit and not sans and l - PR + 6 or l
  c.vie = B.Barre(c, GRIS)
  c.vie:SetPoint("TOPLEFT")
  c.vie:SetSize(lv, h - e)
  c.alerte = c.vie:CreateTexture(nil, "ARTWORK", nil, 1)
  c.alerte:SetAllPoints(c.vie:GetStatusBarTexture())
  c.alerte:SetColorTexture(.9, .2, .16, 1)
  local decoupe = B.Masque(c, false, c.vie:GetStatusBarTexture(), c.alerte)
  B.Bouclier(c, c.vie, 3, decoupe)
  -- Relief léger : une lumière en haut, une ombre en bas. Le bout de la vie brille.
  for _, x in ipairs({ { "TOP", 1, 1, 1, .2, 0 }, { "BOTTOM", 0, 0, 0, 0, .3 } }) do
    local o = c.vie:CreateTexture(nil, "ARTWORK", nil, 2)
    o:SetPoint(x[1] .. "LEFT") o:SetPoint(x[1] .. "RIGHT") o:SetHeight((h - e) / 2) o:SetColorTexture(1, 1, 1)
    o:SetGradient("VERTICAL", CreateColor(x[2], x[3], x[4], x[1] == "TOP" and 0 or .3), CreateColor(x[2], x[3], x[4], x[1] == "TOP" and .2 or 0))
    B.Decoupe(o, decoupe)
  end
  local fin = c.vie:CreateTexture(nil, "ARTWORK", nil, 3)
  fin:SetTexture(B.IMG .. "eclat") fin:SetBlendMode("ADD") fin:SetVertexColor(1, 1, 1, .5 * math.min(1, B.LUEUR))
  fin:SetPoint("TOPRIGHT", c.vie:GetStatusBarTexture(), "TOPRIGHT") fin:SetPoint("BOTTOMRIGHT", c.vie:GetStatusBarTexture(), "BOTTOMRIGHT") fin:SetWidth(petit and 12 or 22)
  B.Decoupe(fin, decoupe)
  -- Soins en route : la suite de la vie, en plus clair.
  local bord = CreateFrame("Frame", nil, c)
  bord:SetAllPoints(c.vie)
  bord:SetClipsChildren(true)
  c.soin = B.Barre(bord, { .5, 1, .65 })
  c.soin:SetSize(lv, h - e)
  B.Decoupe(c.soin:GetStatusBarTexture(), decoupe)
  c.soin:SetPoint("LEFT", c.vie:GetStatusBarTexture(), "RIGHT")
  c:SetClipsChildren(false)
  c.energie = B.Barre(c, B.GLACE)
  c.energie:SetPoint("BOTTOMLEFT", 0, petit and 0 or 1)
  c.energie:SetSize(lv, petit and 2 or 4)
  local t = CreateFrame("Frame", nil, c)
  t:SetAllPoints()
  t:SetFrameLevel(c:GetFrameLevel() + 6)
  c.nom = B.Texte(t, petit and 13 or 16, "LEFT", "SemiBold")
  c.nom:SetPoint(petit and "TOPLEFT" or "LEFT", petit and 9 or 13, petit and -3 or 3)
  c.nom:SetSize(l - (petit and 16 or 78), petit and 16 or 20)
  c.nom:SetWordWrap(false)
  c.pct = B.Texte(t, petit and 13 or 17, "RIGHT", "SemiBold")
  c.pct:SetPoint(petit and "BOTTOMRIGHT" or "RIGHT", petit and -7 or -10, petit and 4 or 3)
  c.marque = t:CreateTexture(nil, "OVERLAY")
  c.marque:SetTexture([[Interface\TargetingFrame\UI-RaidTargetingIcons]])
  c.marque:SetSize(16, 16)
  c.marque:SetPoint("CENTER", c, "TOP")
  -- Chef de groupe et jeu contre joueurs, au bord haut du cadre.
  c.chef = B.Texte(t, petit and 10 or 11, "RIGHT", "SemiBold")
  c.chef:SetPoint("RIGHT", c, "TOPRIGHT", -8, 0)
  -- Réponse à l'appel : un signe dans une pastille, à côté du nom, jamais par-dessus.
  c.pret = CreateFrame("Frame", nil, t)
  c.pret:SetSize(petit and 16 or 22, petit and 16 or 22)
  c.pret:SetPoint(petit and "TOPRIGHT" or "RIGHT", petit and -5 or -66, petit and -2 or 3)
  local rond = B.Image(c.pret, "rond", nil, "BACKGROUND") rond:SetAllPoints() rond:SetVertexColor(.02, .03, .04, .85)
  c.pret.i = B.Image(c.pret, "check", petit and 12 or 16, "OVERLAY") c.pret.i:SetPoint("CENTER")
  function c.pret.Met(s)
    c.pret.etat = s
    c.pret:SetShown(s ~= nil)
    if s then c.pret.i:SetTexture(B.IMG .. s[1]) c.pret.i:SetVertexColor(s[2], s[3], s[4]) end
  end
  c.pret.Met(nil)
  -- Membre visé : un contour clair derrière tout le cadre. Rien ne passe devant la vie.
  c.vise = CreateFrame("Frame", nil, c)
  c.vise:SetPoint("TOPLEFT", -3, 3) c.vise:SetPoint("BOTTOMRIGHT", 3, -3)
  c.vise:SetFrameLevel(math.max(0, c:GetFrameLevel() - 1))
  B.Lamelle(c.vise, B.GLACE[1], B.GLACE[2], B.GLACE[3], 1)
  B.Lumiere(c.vise, "lueur", l * 1.3, h * 2.6, B.GLACE, .5, "BACKGROUND", -1):SetPoint("CENTER")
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
  -- Le raid a sa propre place : huit colonnes ne tiennent pas là où quatre cadres se rapprochent du centre.
  local rr = B.Racine("BIGILUARaidRacine", "tailleGroupe", "raid")
  local groupes = {}
  local function bloc(nom, condition, racine)
    racine = racine or r
    local g = CreateFrame("Frame", nom, racine, "SecureFrameTemplate")
    g:SetPoint("TOPLEFT", racine, "TOPLEFT", 40, -300)
    RegisterStateDriver(g, "visibility", condition)
    g.o, g.l = 0, {}
    groupes[#groupes + 1] = g
    return g
  end
  B.Poignee("groupe", "Groupe", r, "TOPLEFT", 40, -300, 300, 220)
  local g = bloc("BIGILUAGroupe", "[group:raid]hide;[group:party]show;hide")
  local D = B.db
  local GL, GH, ligne = D.groupeLarge, D.groupeHaut, D.groupeSens == "ligne"
  local pas = ligne and GL + (D.groupePortraits and PL + 12 or 0) + D.groupeEcart + 12 or GH + D.groupeEcart
  g:SetSize(ligne and pas * 4 or GL + 10, ligne and GH + 60 or pas * 4)
  for i = 1, 4 do
    local c = unite(g, "party" .. i, GL, GH, false, not D.groupePortraits)
    c:SetPoint("TOPLEFT", (D.groupePortraits and PL + 5 or 4) + (ligne and (i - 1) * pas or 0), ligne and 0 or -(i - 1) * pas)
    g.l[i] = c
    -- À droite : effets négatifs, puis effets lancés par le joueur.
    B.Garde("effets du groupe", function()
      local l = {}
      if D.groupeDebuffs > 0 then 
        -- Ce que le joueur peut dissiper passe devant, en plus grand.
        if D.groupeDissipe then
          l[#l + 1] = { filtre = "HARMFUL|RAID", taille = math.floor(D.groupeTailleDebuffs * 1.25), max = math.min(3, D.groupeDebuffs) }
          l[#l + 1] = { filtre = "HARMFUL|!RAID", taille = math.floor(D.groupeTailleDebuffs * .8), max = D.groupeDebuffs }
        else l[#l + 1] = { filtre = "HARMFUL", taille = D.groupeTailleDebuffs, max = D.groupeDebuffs } end
      end
      if D.groupeBuffs > 0 then l[#l + 1] = { filtre = "HELPFUL|PLAYER", taille = D.groupeTailleBuffs, max = D.groupeBuffs } end
      if #l > 0 then B.Auras(c, c.u, false, l, false, ligne and { "TOPLEFT", "BOTTOMLEFT", 0, -4, GL } or { "TOPLEFT", "TOPRIGHT", 6, -4, 260 }) end
    end)()
  end
  for _, c in ipairs(g.l) do B.Garde("effets privés du groupe", function() B.EffetsPrives(c, c.u, 1, 30, "RIGHT", "LEFT", D.groupePortraits and -PL - 10 or -6, 0, 1) end)() end
  local d = bloc("BIGILUARaid", "[group:raid]show;hide", rr)
  local RL, RH = D.raidLarge, D.raidHaut
  local pl, ph, lignes = RL + D.raidEcart, RH + D.raidEcart, D.raidSens == "lignes"
  d:SetSize((lignes and 5 or 8) * pl, (lignes and 8 or 5) * ph)
  B.Poignee("raid", "Raid", rr, "TOPLEFT", 40, -300, d:GetWidth(), d:GetHeight())
  for i = 1, 40 do
    local c = unite(d, "raid" .. i, RL, RH, true, not D.raidPortraits)
    local a, b = math.floor((i - 1) / 5), (i - 1) % 5
    if lignes then a, b = b, a end
    c:SetPoint("TOPLEFT", a * pl, -b * ph)
    d.l[i] = c
    B.Garde("effets du raid", function()
      local l = { { filtre = "HELPFUL|PLAYER", taille = 13, max = 1 } }
      if D.raidDebuffs > 0 then table.insert(l, 1, { filtre = D.raidFiltre == "tous" and "HARMFUL" or "HARMFUL|RAID", taille = 16, max = D.raidDebuffs }) end
      B.Auras(c, c.u, true, l, false, { "BOTTOMLEFT", "BOTTOMLEFT", 7, 4, 90 })
    end)()
  end

  -- Une colonne par groupe du raid : le numéro d'un joueur (raid7) ne dit pas dans quel groupe il est. Déplacement interdit en combat.
  local aRanger = false
  local function range()
    aRanger = InCombatLockdown()
    if aRanger or not IsInRaid() then return end
    local n, seuls = {}, {}
    local function pose(i, a)
      local b = n[a] or 0
      n[a], a = b + 1, a - 1
      if lignes then a, b = b, a end
      d.l[i]:ClearAllPoints() d.l[i]:SetPoint("TOPLEFT", a * pl, -b * ph)
    end
    for i = 1, 40 do
      local _, _, a = GetRaidRosterInfo(i)
      if a then pose(i, a) else seuls[#seuls + 1] = i end
    end
    -- Cadres sans joueur : dans les places libres. Un joueur arrivé en combat n'en recouvre jamais un autre.
    local a = 1
    for _, i in ipairs(seuls) do
      while a < 8 and (n[a] or 0) >= 5 do a = a + 1 end
      pose(i, a)
    end
  end
  for _, c in ipairs(d.l) do B.Garde("effets privés du raid", function() B.EffetsPrives(c, c.u, 1, 22, "CENTER", "CENTER", 0, 0, 1) end)() end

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
  pet:SetPoint("BOTTOMRIGHT", y, "BOTTOM", -450, 392)
  B.Poignee("familier", "Familier", y, "BOTTOMRIGHT", -450, 392, 168, 28)
  groupes[#groupes + 1] = { l = { pet }, o = 0, SetAlpha = function(_, a) pet:SetAlpha(a) end, IsMouseOver = function(_, ...) return pet:IsMouseOver(...) end, IsShown = function() return pet:IsShown() end }

  for _, n in ipairs({ "PartyFrame", "CompactPartyFrame", "CompactRaidFrameContainer", "PetFrame", "FocusFrame" }) do B.Cacher(_G[n]) end
  -- Les outils de raid de Blizzard (marques au sol, appel) restent : le volet revient à l'approche du bord gauche.
  local outils, oo = CompactRaidFrameManager, 0

  local e = CreateFrame("Frame")
  for _, n in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_FOCUS_CHANGED", "UNIT_PET", "PLAYER_TARGET_CHANGED", "RAID_TARGET_UPDATE", "READY_CHECK", "READY_CHECK_CONFIRM", "READY_CHECK_FINISHED", "PARTY_LEADER_CHANGED", "PLAYER_REGEN_ENABLED" }) do e:RegisterEvent(n) end
  local PRET = { ready = { "check", .5, 1, .6 }, notready = { "x", 1, .4, .35 }, waiting = { "circle-dot-dashed", 1, .85, .4 } }
  local appel = 0 -- un nouvel appel garde ses réponses quand le délai du précédent expire
  -- Les réponses suivent les joueurs : un départ décale les numéros du raid.
  local reponses, enCours, fini = {}, false, false
  local function pret() for _, c in ipairs(tous) do
    local qui, s = UnitExists(c.u) and B.NomComplet(c.u), UnitExists(c.u) and GetReadyCheckStatus(c.u) or nil
    if not connu(s) then s = nil end
    if connu(qui) and qui then reponses[qui] = s or reponses[qui] s = reponses[qui] end
    c.pret.Met(s and PRET[fini and s == "waiting" and "notready" or s] or nil)
  end end
  local function vises() for _, c in ipairs(tous) do local m = UnitExists("target") and UnitExists(c.u) and UnitIsUnit(c.u, "target") if connu(m) then c.vise:SetShown(m) else c.vise:Hide() end end end
  e:SetScript("OnEvent", B.Garde("groupe", function(_, n)
    if n == "PLAYER_REGEN_ENABLED" then if aRanger then range() end for _, c in ipairs(tous) do if UnitExists(c.u) then tout(c) end end return end
    if n == "GROUP_ROSTER_UPDATE" or n == "PLAYER_ENTERING_WORLD" then range() vises() if enCours then pret() end end
    if n == "PLAYER_FOCUS_CHANGED" or n == "UNIT_PET" then vises() end
    if n == "PLAYER_TARGET_CHANGED" then vises()
    elseif n:find("^READY") then if n == "READY_CHECK" then appel, reponses, enCours = appel + 1, {}, true end fini = n == "READY_CHECK_FINISHED" pret() if n == "READY_CHECK_FINISHED" then local la = appel C_Timer.After(6, function() if la ~= appel then return end enCours = false for _, c in ipairs(tous) do c.pret.Met(nil) end end) end
    else for _, c in ipairs(tous) do if n == "PLAYER_FOCUS_CHANGED" and c == focus or n == "UNIT_PET" and c.u == "pet" then c.vie.neuf, c.saute = true, true end tout(c) c.saute = nil if n == "PLAYER_FOCUS_CHANGED" and c == focus or n == "GROUP_ROSTER_UPDATE" then for _, a in ipairs(c.auras) do a:UpdateAllAuras() end end end end
  end))
  B.relit[#B.relit + 1] = function() for _, c in ipairs(tous) do tout(c) end end
  C_Timer.NewTicker(.3, B.Garde("portée", function()
    for i = 1, 2 do if groupes[i]:IsShown() then for _, c in ipairs(groupes[i].l) do if UnitExists(c.u) then
      -- Distance non vérifiée par le jeu : le membre n'est pas estompé. Les deux réponses peuvent être secrètes.
      local pres, verifie = UnitInRange(c.u)
      c:SetAlphaFromBoolean(verifie, C_CurveUtil.EvaluateColorValueFromBoolean(pres, 1, D.groupeLoin), 1)
    end end end end
  end))
  e:SetScript("OnUpdate", B.Garde("affichage du groupe", function(_, dt)
    for i, k in ipairs(groupes) do
      if k:IsShown() then
        -- La présence du groupe et du raid se règle à part de celle du familier.
        local cle = i <= 2 and "groupe" or "familier"
        local survol = k:IsMouseOver(60, -60, -60, 60)
        local montre = InCombatLockdown() or survol
        if not montre then for _, c in ipairs(k.l) do if c.blesse and UnitExists(c.u) then montre = true end end end
        local but = B.Vise(cle, montre and 1 or 0, survol) * B.Opacite(cle)
        k.o = B.Vers(k.o, but, dt, but > k.o and 12 or 3)
        k:SetAlpha(k.o)
        -- Un modèle 3D ignore la transparence de son parent : sans cela, le portrait du familier reste seul à l'écran.
        for _, c in ipairs(k.l) do
          local p, vu = c.portrait, k.o > .02
          if p.vu_ ~= vu then p.vu_ = vu p:SetShown(vu and not p.absent) end
          if p.m and (k.o < 1 or p.m.o_ ~= 1) then p.m.o_ = k.o p.m:SetModelAlpha(k.o) end
        end
      end
    end
    if outils then oo = B.Vers(oo, outils:IsMouseOver(20, -20, -20, 60) and 1 or 0, dt, 9) outils:SetAlpha(oo) end
  end))
  for _, c in ipairs(tous) do tout(c) end
end }
