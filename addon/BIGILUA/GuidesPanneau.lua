local _, B = ...
-- L'étape du guide en jeu : boussole, distance, consignes, et la suite. Au survol : retour, fait, et le détail complet.
-- Même place et même dessin que la flèche de BigiTools ; un seul des deux est à l'écran.
B.modules[#B.modules + 1] = { "panneau du guide", function()
  local G = B.Guides
  if B.Eteint("guides") then return end
  local LARGE, LIGNES = 350, 4
  local r = B.Racine("BIGILUAGuide", "tailleGuide", "guide")
  r:SetFrameStrata("MEDIUM")
  B.Poignee("guide", "Guide", r, "TOP", 0, -150, LARGE, 190)
  local f = CreateFrame("Frame", nil, r)
  f:SetPoint("TOP", 0, -150) f:SetSize(LARGE, 190) f:SetAlpha(0) f:Hide()
  B.cadreGuide = f
  local c, peint = B.Boussole(f) c:SetPoint("TOP")
  local function texte(taille, graisse, a, b, d)
    local t = B.Texte(f, taille, "CENTER", graisse) t:SetWidth(LARGE) t:SetTextColor(a, b, d) t:SetShadowColor(0, 0, 0, 1) t:SetShadowOffset(1, -1)
    if t.SetMaxLines then t:SetMaxLines(2) end
    return t
  end
  local function contour(t, taille, graisse) t:SetFont(graisse and B.POLICE:gsub("Medium", graisse) or B.POLICE, taille * B.CORPS, B.CONTOURJEU) end
  local dist = texte(21, "SemiBold", 1, 1, 1) contour(dist, 21, "SemiBold")
  local lignes = {}
  for i = 1, LIGNES do lignes[i] = texte(i == 1 and 17 or 15, nil, i == 1 and 1 or .8, i == 1 and 1 or .86, i == 1 and 1 or .9) contour(lignes[i], i == 1 and 17 or 15) end
  local suite = texte(14, nil, .8, .86, .9) contour(suite, 14)
  local eclat = B.Lumiere(f, "lueur", LARGE * 1.3, 90, B.OR, 1, "BACKGROUND") eclat:SetAlpha(0)

  local retour, fait = B.Bouton(f, 76, 26, "Retour", function() G.Retour() end), B.Bouton(f, 76, 26, "Fait", function() G.Fait() end, true)
  retour:SetPoint("RIGHT", c, "LEFT", -22, 0) fait:SetPoint("LEFT", c, "RIGHT", 22, 0)
  retour:SetAlpha(0) fait:SetAlpha(0) retour:Hide() fait:Hide()

  local function hexa(t) return ("|cff%02x%02x%02x"):format(t[1] * 255, t[2] * 255, t[3] * 255) end
  local OR, GLACE = hexa(B.OR), hexa(B.GLACE)
  local function dit(l)
    local t = l.text
    if l.need and l.have and l.need ~= 0 and not t:find("%d+%s*/%s*%d+") then t = ("%s %s%s/%s%s|r"):format(t, GLACE, l.have, l.need, l.unit or "") end
    return t
  end
  local montree, b
  -- Guillemets collés à leur mot : jamais seuls au bout ou au début d'une ligne.
  local function pose(t, s) t:SetText((s:gsub("« ", "«\194\160"):gsub(" »", "\194\160»"))) end
  -- Hauteur occupée, pour que la zone de souris suive les textes.
  local function ecrit()
    local e = G.Etat()
    if not G.Actif() or not e then return end
    local l = {}
    local apres
    if e.finished then
      l[1] = "Guide « " .. e.guide .. " » terminé."
      apres = "Clic ici : choisir la suite."
    else
      for _, x in ipairs(e.lines) do l[#l + 1] = dit(x) end
      for _, x in ipairs(e.also) do l[#l + 1] = "|cffccdbe6En chemin :|r " .. dit(x) end
      if e.next and e.lines[1] and e.next ~= e.lines[1].text then apres = "Ensuite : " .. e.next end
    end
    local y = c:IsShown() and 87 or 4
    dist:ClearAllPoints() dist:SetPoint("TOP", 0, -y)
    if (dist:GetText() or "") ~= "" then y = y + 27 end
    for i, t in ipairs(lignes) do
      t:SetShown(l[i] ~= nil)
      if l[i] then
        pose(t, i == LIGNES and #l > LIGNES and "|cffccdbe6et " .. #l - LIGNES + 1 .. " autres, au survol|r" or l[i])
        t:ClearAllPoints() t:SetPoint("TOP", 0, -y) y = y + (t:GetStringHeight() or 16) + 5
      end
    end
    suite:SetShown(apres ~= nil)
    if apres then pose(suite, apres) suite:ClearAllPoints() suite:SetPoint("TOP", 0, -y) y = y + (suite:GetStringHeight() or 14) + 5 end
    f:SetHeight(y)
    if b then b:SetSize(e.finished and LARGE or 82, e.finished and y or 82) end
    -- Étape franchie : la nouvelle consigne s'éclaire un instant.
    local cle = (e.guide or "") .. ":" .. tostring(e.i or "fin")
    if montree and montree ~= cle and B.db.anims then
      eclat:ClearAllPoints() eclat:SetPoint("CENTER", lignes[1])
      B.Tween(f, "m_e", 1, 0, 1.1, function(_, v) eclat:SetAlpha(v * .4 * (B.LUEUR or 1)) end)
      B.Tween(f, "m_t", 0, 1, .35, function(_, v) for _, t in ipairs(lignes) do t:SetAlpha(v) end suite:SetAlpha(v) end)
    end
    montree = cle
  end
  local function detail()
    local e, p = G.Etat(), G.Plan()
    if not e or not p then return end
    GameTooltip:SetOwner(f, "ANCHOR_NONE") GameTooltip:ClearAllPoints() GameTooltip:SetPoint("TOPRIGHT", f, "TOPLEFT", -14, 0)
    GameTooltip:SetText(p.title, 1, 1, 1)
    if e.finished then GameTooltip:AddLine("Terminé", B.OR[1], B.OR[2], B.OR[3])
    else
      GameTooltip:AddLine("Étape " .. e.index .. " sur " .. e.total .. (e.zone and " · " .. e.zone or ""), .7, .78, .84)
      for _, x in ipairs(e.lines) do GameTooltip:AddLine(dit(x), 1, 1, 1, true) end
      for _, x in ipairs(e.also) do GameTooltip:AddLine("En chemin : " .. dit(x), .85, .9, .94, true) end
      for _, x in ipairs(e.notes) do GameTooltip:AddLine(x, B.OR[1], B.OR[2], B.OR[3], true) end
      if e.next then GameTooltip:AddLine("Ensuite : " .. e.next, .7, .78, .84, true) end
    end
    GameTooltip:AddLine("Clic : les guides", .7, .78, .84) GameTooltip:AddLine("Clic droit : actions", .7, .78, .84)
    GameTooltip:Show()
  end
  -- Seule la boussole prend la souris : le monde reste cliquable derrière les textes.
  b = CreateFrame("Button", nil, f)
  b:SetSize(82, 82) b:SetPoint("TOP") b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", B.Garde("guide, clic", function(_, bouton)
    if bouton == "RightButton" then
      MenuUtil.CreateContextMenu(b, function(_, m)
        local p = G.Plan()
        if not p then return end
        m:CreateTitle(p.title)
        m:CreateButton("Étape faite", function() G.Fait() end)
        m:CreateButton("Étape précédente", function() G.Retour() end)
        m:CreateButton("Choisir un autre guide", function() B.PageGuides() end)
        m:CreateButton("Arrêter le guide", function() G.Arrete() end)
      end)
    elseif B.PageGuides then B.PageGuides(G.Plan() and G.Plan().id) end
  end))
  b:SetScript("OnEnter", B.Garde("guide, survol", detail))
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)

  G.Abonne(function() ecrit() end)
  B.echelles[#B.echelles + 1] = function() ecrit() end
  local o, tic, couvert, sur, tenu, zone, vs = 0, 9, false, false, 0, nil, 0
  local function cap()
    local e = G.Etat()
    local x, y, reste, px, py = G.Cap()
    local face = GetPlayerFacing and GetPlayerFacing()
    local s
    local _, v = G.But()
    if not e or e.finished and not (G.But() or {}).mort then s = ""
    elseif v and v.now then s = OR .. v.text .. "|r"
    elseif UnitOnTaxi("player") then s = "|cffccdbe6En vol|r"
    elseif not px then
      if e.target and not UnitPosition("player") then s = "|cffccdbe6Pas de position ici|r"
      elseif e.target then s = "|cffccdbe6Autre continent" .. (e.zone and " : " .. e.zone or "") .. "|r" else s = "" end
    else
      local but = G.But()
      local arrive = reste <= math.max(6, math.min(but.r, 15))
      if e.hunt and not v and not but.mort and reste <= 40 then s = GLACE .. "Zone de chasse|r · " .. e.hunt arrive = true
      elseif arrive then s = GLACE .. "Sur place|r"
      else s = reste >= 1000 and ("%.1f km"):format(reste / 1000):gsub("%.", ",") or ("%d m"):format(math.floor(reste + .5)) end
      if but.mort then s = s .. "  " .. OR .. but.nom .. "|r" elseif v and v.text then s = s .. "  " .. OR .. v.text .. "|r" end
      if B.Connu(face) and face then
        local a = (math.atan2(y - py, x - px) - face + math.pi) % (2 * math.pi) - math.pi
        peint(a, reste, arrive)
        return s
      end
    end
    peint()
    return s
  end
  local avant, boussole
  f:SetScript("OnUpdate", B.Garde("guide, image", function(_, dt)
    local s = cap()
    if s ~= avant or c:IsShown() ~= boussole then
      local vide = (s == "") ~= ((avant or "") == "")
      avant = s dist:SetText(s)
      if vide or c:IsShown() ~= boussole then boussole = c:IsShown() ecrit() end
    end
  end))
  local veille = CreateFrame("Frame")
  veille:SetScript("OnUpdate", B.Garde("guide, présence", function(_, dt)
    local actif = G.Actif() and G.Etat() ~= nil
    if not actif and o == 0 then return end
    tic = tic + dt
    if tic > .1 then
      if tic > 5 or not zone or zone > .5 then zone = 0 ecrit() end
      tic, zone, couvert, sur = 0, zone + .1, B.Couvert(f), f:IsShown() and f:IsMouseOver(8, -8, -8, 8)
    end
    local but = actif and not couvert and not B.roueVue and B.Vise("guide", 1, sur) or 0
    if InCombatLockdown() and not sur then but = math.min(but, B.db.guideCombat) end
    o = B.Vers(o, but, dt, but > o and 6 or 12)
    if o < .01 and but == 0 then o = 0 end
    f:SetShown(o > 0 and (B.repereVu or 0) < .99)
    f:SetAlpha(o * B.Opacite("guide") * (1 - (B.dialogueVu or 0)) * (1 - (B.repereVu or 0)))
    vs = B.Vers(vs, sur and 1 or 0, dt, 12)
    for _, x in ipairs({ retour, fait }) do x:SetShown(vs > .03) x:SetAlpha(vs) end
  end))
end }
-- Le cadre du guide affiché, pour ce qui se range autour.
function B.CadreGuide()
  if B.cadreRepere and B.cadreRepere:IsShown() then return B.cadreRepere end
  if B.cadreGuide and B.cadreGuide:IsShown() then return B.cadreGuide end
  if BigiToolsGuideFrame and BigiToolsGuideFrame:IsShown() then return BigiToolsGuideFrame end
end

-- Un lieu demandé par le joueur, sur la carte ou dans l'encyclopédie : la flèche et le feu follet y mènent, puis reviennent au guide.
-- Chaque personnage garde le sien.
local function reperes() local d = BIGILUA_DB if type(d.reperes) ~= "table" then d.reperes = {} end return d.reperes end
function B.VaVers(carte, a, b, nom)
  C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(carte, a, b))
  if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
  B.repereVoulu = { carte, a, b, nom = nom }
  reperes()[B.CleProfil()] = { carte, a, b, nom = nom }
end
function B.RepereFini(enleve)
  B.repereVoulu = nil reperes()[B.CleProfil()] = nil
  if enleve then C_Map.ClearUserWaypoint() end
end
B.modules[#B.modules + 1] = { "repère demandé", function()
  local r = B.Racine("BIGILUARepere", "tailleGuide", "guide")
  r:SetFrameStrata("MEDIUM")
  r:SetFrameLevel(60)
  local f = CreateFrame("Frame", nil, r)
  f:SetPoint("TOP", 0, -150) f:SetSize(350, 140) f:SetAlpha(0) f:Hide()
  B.cadreRepere = f
  local c, peint = B.Boussole(f) c:SetPoint("TOP")
  local function texte(taille, graisse, y)
    local t = B.Texte(f, taille, "CENTER", graisse) t:SetWidth(350) t:SetPoint("TOP", 0, y) t:SetShadowColor(0, 0, 0, 1) t:SetShadowOffset(1, -1)
    t:SetFont(graisse and B.POLICE:gsub("Medium", graisse) or B.POLICE, taille * B.CORPS, B.CONTOURJEU)
    return t
  end
  local dist, nom = texte(21, "SemiBold", -87), texte(17, nil, -114)
  local b = CreateFrame("Button", nil, f) b:SetSize(82, 82) b:SetPoint("TOP") b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnEnter", B.Garde("repère, survol", function()
    GameTooltip:SetOwner(f, "ANCHOR_NONE") GameTooltip:ClearAllPoints() GameTooltip:SetPoint("TOPRIGHT", f, "TOPLEFT", -14, 0)
    GameTooltip:SetText(B.repereVoulu and B.repereVoulu.nom or "Repère", 1, 1, 1)
    GameTooltip:AddLine("Clic : sur la carte", .7, .78, .84) GameTooltip:AddLine("Clic droit : retirer le repère", .7, .78, .84)
    GameTooltip:Show()
  end))
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnClick", B.Garde("repère, clic", function(_, bouton)
    local v = B.repereVoulu
    if not v then return end
    if bouton == "RightButton" then GameTooltip:Hide() B.RepereFini(true) elseif B.CarteLieu then B.CarteLieu(v[1], v[2], v[3]) end
  end))
  local s = reperes()[B.CleProfil()]
  if type(s) == "table" and s[3] then B.repereVoulu = { s[1], s[2], s[3], nom = s.nom } end
  local o, tic, couvert, vide = 0, 9, false, 0
  local abs = math.abs
  -- La place de la flèche affichée : celle de BigiTools si elle est à l'écran, sinon celle du guide.
  local surBT
  local function range()
    local g = B.compasBigiTools and BigiToolsGuideFrame:IsShown() and not B.Guides.Actif()
    if g == surBT then return end
    surBT = g
    f:ClearAllPoints()
    if g then f:SetPoint("TOP", B.compasBigiTools, "TOP") r:SetFrameStrata(BigiToolsGuideFrame:GetFrameStrata())
    else f:SetPoint("TOP", 0, -150) r:SetFrameStrata("MEDIUM") end
    r:SetFrameLevel(60) f:SetFrameLevel(61) b:SetFrameLevel(64)
  end
  local trace
  -- Le trajet se dessine aussi sur la carte.
  local function dessine(v)
    local p = v and v.pts or nil
    if p == trace then return end
    trace = p
    BigiUI.Trace("repere", p and { c = v.c, pts = p, couleur = { .4, .9, 1 } } or nil)
  end
  local function veille()
    local v = B.repereVoulu
    dessine(v)
    if not v then return end
    range()
    local w = C_Map.HasUserWaypoint and C_Map.HasUserWaypoint() and C_Map.GetUserWaypoint()
    -- À la connexion, le jeu rend le repère après quelques secondes.
    if not w or not w.position then vide = vide + 1 if vide > 40 or v.vu then B.RepereFini() end return end
    vide, v.vu = 0, true
    if w.uiMapID ~= v[1] or abs(w.position.x - v[2]) > 2e-4 or abs(w.position.y - v[3]) > 2e-4 then B.RepereFini() return end
    if not v.x then
      local ok, cont, m = pcall(C_Map.GetWorldPosFromMapPos, v[1], CreateVector2D(v[2], v[3]))
      if ok and B.Connu(m) and m then local x, y = m:GetXY() if B.Connu(x) then v.x, v.y, v.c = x, y, cont end end
    end
  end
  local avant
  CreateFrame("Frame"):SetScript("OnUpdate", B.Garde("repère demandé", function(_, dt)
    tic = tic + dt
    if tic > .25 then tic = 0 veille() couvert = f:IsShown() and B.Couvert(f) end
    local v = B.repereVoulu
    if not v and o == 0 then return end
    o = B.Vers(o, v and 1 or 0, dt, 8)
    if o < .01 and not v then o = 0 end
    B.repereVu = o
    local a = o * (couvert and 0 or 1) * (B.roueVue and 0 or 1) * (1 - (B.dialogueVu or 0)) * (InCombatLockdown() and B.db.guideCombat or 1)
    f:SetShown(o > 0) f:SetAlpha(a) b:EnableMouse(a > .05)
    if not v then return end
    local x, y, reste, px, py = B.Guides.Cap(v)
    local dit
    if px then
      if (v.x - px) ^ 2 + (v.y - py) ^ 2 < 64 and not UnitOnTaxi("player") then
        if B.Avis then B.Avis("Arrivé : " .. (v.nom or "repère")) end
        B.RepereFini(true) return
      end
      local face = GetPlayerFacing and GetPlayerFacing()
      if B.Connu(face) and face then peint((math.atan2(y - py, x - px) - face + math.pi) % (2 * math.pi) - math.pi, reste, false) else peint() end
      dit = reste >= 1000 and ("%.1f km"):format(reste / 1000):gsub("%.", ",") or ("%d m"):format(math.floor(reste + .5))
    else peint() dit = v.x and "Autre continent" or "" end
    if dit ~= avant then avant = dit dist:SetText(dit) end
    if nom.dit ~= (v.nom or "Repère") then nom.dit = v.nom or "Repère" nom:SetText(nom.dit) end
  end))
end }
